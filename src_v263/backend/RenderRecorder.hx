package backend;

import lime.app.Application;
import lime.math.Rectangle;
import sys.FileSystem;
import sys.io.Process;

/**
 * 渲染模式：把当前歌曲逐帧渲染成 MP4。
 *
 * 原理和 JSE / JS Engine 的 Rendering Mode 一致，但时间轴自己接管：
 *   1. 不播放任何音频，歌曲时间由「固定步长」推进：每帧 +1000/fps 毫秒；
 *   2. PlayState.update 的 elapsed 被强制成 1/fps，所有补间/计时器/动画都按同一节奏走；
 *   3. 每帧画完之后用 window.readPixels() 抓游戏区域，直接写进 ffmpeg 的 stdin；
 *   4. ffmpeg 用 rawvideo(rgba) 管道吃数据，边渲边编码，内存占用恒定。
 *
 * v184 关键修正：必须是「一次 update 对应一帧画面」。
 * 以前开了 FlxG.fixedTimestep，FlxGame 会在慢帧里一口气补跑好几次 update，
 * 每次 update 都推进 1/fps 的歌曲时间，但 postDraw 只抓到一帧 —— 于是掉帧时
 * 歌往前走得比录下来的帧快，渲染时长被钉在真实时间上，低 fps 也快不起来。
 * 现在固定步长关闭，一帧一 update 一抓图，渲染速度只取决于机器画多快。
 */
class RenderRecorder
{
	public static var active:Bool = false;
	/** v190：已登记但还没真正开录（等歌曲正式开始才 arm） */
	public static var pending:Bool = false;
	public static var frame:Int = 0;
	public static var fps:Float = 60;
	public static var outFile:String = '';
	/** v291：本首歌曲名，成片写完后找 Inst/Voices 用 */
	public static var songRef:String = '';
	public static var lastError:String = '';
	public static var finished:Bool = false;
	public static var droppedFrames:Int = 0;

	static var process:Process = null;
	static var wroteFirstFrame:Bool = false;
	static var gcAccum:Float = 0;
	static var savedTimeScale:Float = 1;
	static var hooked:Bool = false;
	static var savedFixedTimestep:Bool = true;

	// v190：抓到的帧先塞进队列，由后台线程写进 ffmpeg 的 stdin。
	// 以前是在主线程里直接 writeBytes，ffmpeg 一旦编码慢（或者启动失败卡住），
	// 主线程就阻塞在管道写入上，窗口直接被系统标成「未响应」。
	#if cpp
	static var wq:Array<haxe.io.Bytes> = [];
	static var wqLock:sys.thread.Mutex = null;
	static var writerAlive:Bool = false;
	static var writerStarted:Bool = false;
	static var writerBusy:Bool = false;
	static var queueCap:Int = 3;
	#end

	// v184：上一帧的真实耗时（秒），用来把 timeScale 折算成「恰好 1/fps」
	public static var lastRealDelta:Float = 0;
	static var lastStamp:Float = 0;
	static var savedMaxElapsed:Float = 0.1;
	static var startStamp:Float = 0;

	inline public static function step():Float
	{
		return 1.0 / (fps > 0 ? fps : 60);
	}

	/**
	 * 让游戏内部时间恰好走 1/fps：FlxGame 里 FlxG.elapsed = timeScale * 真实帧时间，
	 * 所以按上一帧实测的真实耗时反推 timeScale。掉帧时 timeScale 会被压小，
	 * 补间/计时器/动画一起变慢，画面不会跳，渲染也只是花更久，不会偷帧。
	 */
	public static function applyTimeScale(targetElapsed:Float):Void
	{
		var d:Float = lastRealDelta;
		if (d < 0.00002) d = 0.00002;
		var ts:Float = targetElapsed / d;
		if (ts < 0.001) ts = 0.001;
		if (ts > 64.0) ts = 64.0; // 低目标帧率（20~30）+ 机器很快时会算出十几倍，别夹太死
		FlxG.timeScale = ts;
	}

	public static function begin(songName:String):Void
	{
		if (active || pending) return;
		if (!ClientPrefs.data.ffmpegMode) return;

		fps = ClientPrefs.data.targetFPS;
		if (fps < 1) fps = 60;

		// v190：这里只做「登记」，绝不碰帧率 / fixedTimestep / timeScale。
		// 真正开录放在 arm()（PlayState.startSong 里调）：
		// 进谱面、加载资源、倒计时这几个阶段都按平时的帧率跑，
		// 不会再出现「一开渲染模式就卡在未响应、谱面进不去」。
		pending = true;
		active = false;
		songRef = songName;
		frame = 0;
		gcAccum = 0;
		finished = false;
		lastError = '';
		droppedFrames = 0;
		wroteFirstFrame = false;
		process = null;

		lastRealDelta = step();
		lastStamp = haxe.Timer.stamp();
		startStamp = lastStamp;

		var dir:String = ClientPrefs.data.renderPath;
		if (dir == null || dir.length < 1) dir = 'assets/gameRenders/';
		if (!StringTools.endsWith(dir, '/') && !StringTools.endsWith(dir, '\\')) dir += '/';
		try
		{
			if (!FileSystem.exists(dir)) FileSystem.createDirectory(dir);
		}
		catch (e:Dynamic) {}

		var safe:String = sanitize(songName);
		outFile = dir + safe + '.mp4';
		var n:Int = 1;
		while (FileSystem.exists(outFile))
		{
			outFile = dir + safe + '_' + n + '.mp4';
			n++;
		}

		if (!hooked)
		{
			hooked = true;
			FlxG.signals.postDraw.add(onPostDraw);
			FlxG.signals.preStateSwitch.add(onStateSwitch);
		}
		trace('[render] queued fps=' + fps + ' -> ' + outFile);
	}

	/**
	 * v190：真正开录。由 PlayState.startSong() 在歌曲正式开始那一刻调用，
	 * 这时候谱面已经完全建好，再提升帧率就不会把流程卡死。
	 */
	public static function arm():Void
	{
		if (!pending || active) return;
		pending = false;
		active = true;

		// v184：渲染速度不受视频帧率限制，机器能画多快就画多快；
		// v190：但上限从 1200 收到 240。1200 意味着每秒往管道里灌好几个 GB 的原始帧，
		// ffmpeg 根本吃不下，队列/管道一堵就会拖死主线程。
		var cap:Int = Std.int(Math.max(60, fps));
		if (ClientPrefs.data.unlockFPS && cap < 240) cap = 240;
		if (cap > 240) cap = 240;
		FlxG.updateFramerate = cap;
		FlxG.drawFramerate = cap;

		// v184：固定步长必须关掉，一帧一 update 一抓图，掉帧就真的慢下来，不会偷帧
		savedFixedTimestep = FlxG.fixedTimestep;
		FlxG.fixedTimestep = false;
		savedMaxElapsed = FlxG.maxElapsed;
		FlxG.maxElapsed = 1.0;
		FlxG.autoPause = false;
		savedTimeScale = FlxG.timeScale;

		lastRealDelta = step();
		lastStamp = haxe.Timer.stamp();
		startStamp = lastStamp;
		trace('[render] arm fps=' + fps + ' cap=' + cap);
	}

	static function sanitize(s:String):String
	{
		if (s == null || s.length < 1) return 'render';
		var out:String = '';
		for (i in 0...s.length)
		{
			var c:String = s.charAt(i);
			if (c == '/' || c == '\\' || c == ':' || c == '*' || c == '?' || c == '"' || c == '<' || c == '>' || c == '|')
				out += '_';
			else
				out += c;
		}
		return out;
	}

	static function startFfmpeg(w:Int, h:Int):Bool
	{
		var enc:String = ClientPrefs.data.vidEncoder;
		if (enc == null || enc.length < 1) enc = 'libx264';
		var bitrate:Int = Std.int(ClientPrefs.data.renderBitrate * 1000000);
		if (bitrate < 100000) bitrate = 100000;

		var args:Array<String> = [
			'-hide_banner', '-loglevel', 'error', '-y',
			'-f', 'rawvideo', '-pix_fmt', 'rgba',
			'-s', w + 'x' + h,
			'-r', Std.string(Std.int(Math.max(1, fps))),
			'-i', '-',
			// h264 要求宽高为偶数，奇数尺寸在这里补齐
			'-vf', 'scale=trunc(iw/2)*2:trunc(ih/2)*2',
			'-c:v', enc,
			'-b:v', Std.string(bitrate),
			'-pix_fmt', 'yuv420p',
			outFile
		];

		try
		{
			process = new Process('ffmpeg', args);
			return true;
		}
		catch (e:Dynamic)
		{
			process = null;
			lastError = 'ffmpeg 启动失败：' + Std.string(e)
				+ '\n请把 ffmpeg.exe 放到游戏根目录（和 PsychEngine.exe 同目录），或加入 PATH。';
			trace('[render] ' + lastError);
			return false;
		}
	}

	static function onPostDraw():Void
	{
		if (!active) return;

		// v184：这一帧画完的真实耗时 -> 下一帧的 timeScale 依据
		var now:Float = haxe.Timer.stamp();
		if (lastStamp > 0)
		{
			var d:Float = now - lastStamp;
			if (d > 0.00002) lastRealDelta = d;
		}
		lastStamp = now;

		var win = Application.current.window;
		if (win == null) return;

		var sm = FlxG.scaleMode;
		var gw:Int = Std.int(sm.gameSize.x);
		var gh:Int = Std.int(sm.gameSize.y);
		if (gw < 2 || gh < 2) return;

		var img:lime.graphics.Image = null;
		try
		{
			img = win.readPixels(new Rectangle(Std.int(sm.offset.x), Std.int(sm.offset.y), gw, gh));
		}
		catch (e:Dynamic)
		{
			lastError = 'readPixels 失败：' + Std.string(e);
			end();
			return;
		}
		if (img == null || img.buffer == null) return;

		var bytes = img.buffer.data.buffer;
		if (bytes == null) return;

		if (process == null)
		{
			if (!startFfmpeg(img.width, img.height))
			{
				end();
				return;
			}
		}

		#if cpp
		pushFrame(bytes);
		wroteFirstFrame = true;
		#else
		try
		{
			process.stdin.writeBytes(bytes, 0, bytes.length);
			process.stdin.flush();
			wroteFirstFrame = true;
			frame++;
		}
		catch (e:Dynamic)
		{
			lastError = '写入 ffmpeg 失败：' + Std.string(e);
			end();
			return;
		}
		#end

		// 按设置每 N 秒强制回收一次，防止亿级谱面的残留对象把内存顶爆
		var rate:Float = ClientPrefs.data.renderGCRate;
		if (rate > 0)
		{
			gcAccum += step();
			if (gcAccum >= rate)
			{
				gcAccum = 0;
				#if cpp
				cpp.vm.Gc.run(false);
				#end
			}
		}
	}

	#if cpp
	/**
	 * v190：把这一帧的像素拷一份丢给后台线程去写管道。
	 * 队列满了说明 ffmpeg 已经跟不上，直接丢帧并计数，主线程照常跑，绝不阻塞。
	 */
	static function pushFrame(src:haxe.io.Bytes):Void
	{
		if (src == null) return;
		if (wqLock == null) wqLock = new sys.thread.Mutex();

		// 背压：队列满就等一小会儿让 ffmpeg 追上，保证视频帧数不会凭空缩水；
		// 只有极端慢（5 秒都腾不出位置）才丢帧，避免这里把主线程永远卡住。
		var waited:Float = 0;
		while (true)
		{
			wqLock.acquire();
			var room:Bool = wq.length < queueCap;
			wqLock.release();
			if (room) break;
			Sys.sleep(0.002);
			waited += 0.002;
			if (waited > 5.0)
			{
				droppedFrames++;
				return;
			}
		}

		var copy:haxe.io.Bytes = haxe.io.Bytes.alloc(src.length);
		copy.blit(0, src, 0, src.length);

		var startWriter:Bool = false;
		wqLock.acquire();
		if (wq.length < queueCap) wq.push(copy);
		else droppedFrames++;
		if (!writerStarted)
		{
			writerStarted = true;
			writerAlive = true;
			startWriter = true;
		}
		wqLock.release();

		if (startWriter) sys.thread.Thread.create(writerLoop);
	}

	static function writerLoop():Void
	{
		while (writerAlive)
		{
			var b:haxe.io.Bytes = null;
			wqLock.acquire();
			if (wq.length > 0) b = wq.shift();
			wqLock.release();

			if (b == null)
			{
				Sys.sleep(0.002);
				continue;
			}

			writerBusy = true;
			var pr:Process = process;
			if (pr != null)
			{
				try
				{
					pr.stdin.writeBytes(b, 0, b.length);
					pr.stdin.flush();
					frame++;
				}
				catch (e:Dynamic)
				{
					lastError = '写入 ffmpeg 失败：' + Std.string(e);
					writerAlive = false;
				}
			}
			writerBusy = false;
		}
	}
	#end

	static function onStateSwitch():Void
	{
		end();
	}

	public static function end():Void
	{
		finished = true;
		var wasEngaged:Bool = active || pending;
		pending = false;
		active = false;

		if (hooked)
		{
			hooked = false;
			try FlxG.signals.postDraw.remove(onPostDraw) catch (e:Dynamic) {};
			try FlxG.signals.preStateSwitch.remove(onStateSwitch) catch (e:Dynamic) {};
		}

		#if cpp
		// 先停写线程、把队列里剩下的帧尽量冲完，再关管道
		writerAlive = false;
		if (wqLock != null)
		{
			var guard:Int = 0;
			while (guard < 300)
			{
				wqLock.acquire();
				var busy:Bool = wq.length > 0 || writerBusy;
				wqLock.release();
				if (!busy) break;
				Sys.sleep(0.005);
				guard++;
			}
			wqLock.acquire();
			wq = [];
			wqLock.release();
		}
		writerStarted = false;
		#end

		if (!wasEngaged) return;

		FlxG.autoPause = ClientPrefs.data.autoPause;

		// 还原固定步长与帧率上限：不还原的话渲染结束后整个游戏会一直跑在渲染用的帧率上
		FlxG.fixedTimestep = savedFixedTimestep;
		FlxG.timeScale = savedTimeScale;
		FlxG.maxElapsed = savedMaxElapsed;
		var restore:Int = ClientPrefs.data.framerate;
		if (restore < 1) restore = 60;
		FlxG.updateFramerate = restore;
		FlxG.drawFramerate = restore;

		if (process != null)
		{
			try process.stdin.close() catch (e:Dynamic) {};
			try process.exitCode(true) catch (e:Dynamic) {}; // 等 ffmpeg 把缓冲写完
			try process.close() catch (e:Dynamic) {};
			process = null;
		}
		trace('[render] done, frames=' + frame + ' dropped=' + droppedFrames + ' -> ' + outFile);

		// v291：成片已写完，这时候才做「后期加音频」。
		// 渲染全程不播音乐（本类从不碰音频设备，歌曲时间靠固定步长推进），
		// 这里是纯离线处理：调一次 ffmpeg 把 Inst/Voices 合进 MP4。
		if (ClientPrefs.data.renderAudio && songRef.length > 0 && FileSystem.exists(outFile))
			attachAudio(songRef, outFile);
		if (startStamp > 0)
		{
			var wall:Float = haxe.Timer.stamp() - startStamp;
			var videoSec:Float = frame / (fps > 0 ? fps : 60);
			trace('[render] wall=' + Std.int(wall) + 's video=' + Std.int(videoSec) + 's avgFPS='
				+ (wall > 0 ? Std.int(frame / wall) : 0) + ' (目标 ' + Std.int(fps) + ')');
		}
	}

	/* ================= v291：渲染完成后的离线加音轨 =================
	 * 只做一件事：视频已经写完了，把这首歌的 Inst/Voices 混进去。
	 * 帧 i 对应歌曲 i*(1000/fps) 毫秒、视频第 i/fps 秒 —— 两边 1:1，
	 * 所以音频按原速直接混，不做任何变速。画面 -c:v copy 直通，不重编码。
	 */

	/** 找这首歌某个音频的真实路径：先 mods，再 assets */
	static function findSongAudio(song:String, key:String):Null<String>
	{
		var s:String = Paths.formatToSongPath(song);
		#if MODS_ALLOWED
		var m:String = Paths.modsSounds('songs', s + '/' + key);
		if (FileSystem.exists(m)) return m;
		#end
		var a:String = 'assets/songs/' + s + '/' + key + '.' + Paths.SOUND_EXT;
		if (FileSystem.exists(a)) return a;
		return null;
	}

	/** 把音频合成进成片；失败或无音频时保留原无声文件 */
	static function attachAudio(song:String, video:String):Void
	{
		var inst:String = findSongAudio(song, 'Inst');
		if (inst == null)
		{
			trace('[render] no Inst for "' + song + '", keep silent video');
			return;
		}

		var audioIns:Array<String> = [inst];
		for (k in ['Voices', 'Voices-Player', 'Voices-Opponent'])
		{
			var p:String = findSongAudio(song, k);
			if (p != null) audioIns.push(p);
		}

		var tmp:String = video + '.mux.mp4';
		try { if (FileSystem.exists(tmp)) FileSystem.deleteFile(tmp); } catch (e:Dynamic) {};

		var args:Array<String> = ['-hide_banner', '-loglevel', 'error', '-y', '-i', video];
		for (p in audioIns) { args.push('-i'); args.push(p); }

		if (audioIns.length == 1)
		{
			args.push('-map'); args.push('0:v');
			args.push('-map'); args.push('1:a');
		}
		else
		{
			var ins:String = '';
			for (i in 1...(audioIns.length + 1)) ins += '[' + i + ':a]';
			args.push('-filter_complex');
			args.push(ins + 'amix=inputs=' + audioIns.length + ':duration=longest[a]');
			args.push('-map'); args.push('0:v');
			args.push('-map'); args.push('[a]');
		}
		args.push('-c:v'); args.push('copy');
		args.push('-c:a'); args.push('aac');
		args.push('-b:a'); args.push('192k');
		args.push('-shortest'); args.push(tmp);

		try
		{
			var proc:Process = new Process('ffmpeg', args);
			var code:Int = proc.exitCode(true);
			proc.close();
			if (code != 0 || !FileSystem.exists(tmp))
			{
				try FileSystem.deleteFile(tmp) catch (e:Dynamic) {};
				lastError = 'ffmpeg audio mux failed code=' + code;
				trace('[render] ' + lastError);
				return;
			}
			FileSystem.deleteFile(video);
			FileSystem.rename(tmp, video);
			trace('[render] audio muxed -> ' + video);
		}
		catch (e:Dynamic)
		{
			lastError = '音频合成失败：' + Std.string(e);
			trace('[render] ' + lastError);
		}
	}

}