package backend;

import lime.app.Application;
import lime.math.Rectangle;
import sys.FileSystem;
import sys.io.Process;
import sys.io.File;

/**
 * 录制模式（v208）：正常游玩的同时，把画面实时录成 MP4。
 *
 * 与渲染模式（RenderRecorder）的根本区别：
 *   - 不接管时间轴：音频照常播、timeScale / fixedTimestep / 帧率上限一律不动；
 *   - 帧率 = 游戏实际运行帧率，录出来就是「玩的时候看到的样子」；
 *   - 掉帧时按真实时间补重复帧（最多补 3 帧），保证视频时长和声音对齐；
 *   - 先写成 .tmp.mp4，等玩家在结束界面按回车/ESC 决定保存还是丢弃。
 *
 * 抓帧和写管道沿用渲染模式那套后台写线程：主线程只做一次像素拷贝，
 * ffmpeg 跟不上时最多等 5 秒就丢帧，绝不把游戏卡成「未响应」。
 */
class LiveRecorder
{
	public static var armed:Bool = false;      // 已登记，等歌曲正式开始
	public static var recording:Bool = false;  // 正在抓帧
	public static var frame:Int = 0;
	public static var fps:Float = 60;
	public static var outFile:String = '';
	public static var tempFile:String = '';
	public static var lastError:String = '';
	public static var droppedFrames:Int = 0;
	public static var finished:Bool = false;

	static var process:Process = null;
	static var hooked:Bool = false;
	static var gcAccum:Float = 0;
	static var lastStamp:Float = 0;
	static var outDir:String = '';
	static var songRef:String = '';             // v260：这首录的歌名，收尾时用来找 Inst/Voices

	// 经典模式：逐帧存图
	static var frameDir:String = '';
	static var frameIndex:Int = 0;

	#if cpp
	static var wq:Array<haxe.io.Bytes> = [];
	static var wqLock:sys.thread.Mutex = null;
	static var writerAlive:Bool = false;
	static var writerStarted:Bool = false;
	static var writerBusy:Bool = false;
	static var queueCap:Int = 2;
	#end

	public static function engaged():Bool
	{
		return armed || recording;
	}

	public static function begin(songName:String):Void
	{
		if (armed || recording) return;
		if (!ClientPrefs.data.recordMode) return;
		// 渲染模式优先：两个一起开会抢同一块画面，两个 ffmpeg 也抢同一份管道
		if (RenderRecorder.active || RenderRecorder.pending) return;

		songRef = songName;
		frame = 0;
		droppedFrames = 0;
		lastError = '';
		finished = false;
		frameIndex = 0;
		frameDir = '';
		gcAccum = 0;
		process = null;
		#if cpp
		wq = [];
		writerStarted = false;
		writerAlive = false;
		#end

		var dir:String = ClientPrefs.data.renderPath;
		if (dir == null || dir.length < 1) dir = 'assets/gameRenders/';
		if (!StringTools.endsWith(dir, '/') && !StringTools.endsWith(dir, '\\')) dir += '/';
		outDir = dir;
		try
		{
			if (!FileSystem.exists(dir)) FileSystem.createDirectory(dir);
		}
		catch (e:Dynamic) {}

		var safe:String = sanitize(songName);
		var stamp:String = '';
		try
		{
			stamp = DateTools.format(Date.now(), '%Y%m%d_%H%M%S');
		}
		catch (e:Dynamic) {}

		var base:String = dir + safe + (stamp.length > 0 ? '_' + stamp : '');
		outFile = base + '.mp4';
		tempFile = base + '.tmp.mp4';

		if (!hooked)
		{
			hooked = true;
			FlxG.signals.postDraw.add(onPostDraw);
			FlxG.signals.preStateSwitch.add(onStateSwitch);
		}
		armed = true;
		trace('[record] queued -> ' + outFile);
	}

	/** 歌曲真正开始那一刻才抓帧：加载谱面、倒计时都不会进录像 */
	public static function arm():Void
	{
		if (!armed || recording) return;
		armed = false;
		recording = true;
		var f:Int = Std.int(FlxG.drawFramerate);
		if (f < 1) f = 60;
		if (f > 240) f = 240;
		fps = f;
		lastStamp = haxe.Timer.stamp();
		FlxG.autoPause = false;
		trace('[record] arm fps=' + fps);
	}

	static function sanitize(s:String):String
	{
		if (s == null || s.length < 1) return 'record';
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
			'-vf', 'scale=trunc(iw/2)*2:trunc(ih/2)*2',
			'-c:v', enc,
			'-b:v', Std.string(bitrate),
			'-pix_fmt', 'yuv420p',
			tempFile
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
			trace('[record] ' + lastError);
			return false;
		}
	}

	/** 经典模式：把这一帧存成图片，结束时再合成 */
	static function saveFrame(img:lime.graphics.Image, idx:Int):Void
	{
		if (frameDir.length < 1)
		{
			frameDir = outDir + 'frames_' + Std.string(Std.int(haxe.Timer.stamp())) + '/';
			try
			{
				if (!FileSystem.exists(frameDir)) FileSystem.createDirectory(frameDir);
			}
			catch (e:Dynamic) {}
		}
		var ext:String = ClientPrefs.data.lossless ? 'png' : 'jpg';
		var name:String = StringTools.lpad(Std.string(idx), '0', 6) + '.' + ext;
		var q:Int = ClientPrefs.data.quality;
		if (q < 1) q = 1;
		if (q > 100) q = 100;
		try
		{
			var data:haxe.io.Bytes = img.encode(ClientPrefs.data.lossless
				? lime.graphics.ImageFileFormat.PNG : lime.graphics.ImageFileFormat.JPEG, q);
			File.saveBytes(frameDir + name, data);
		}
		catch (e:Dynamic)
		{
			lastError = '保存帧失败：' + Std.string(e);
		}
	}

	static function onPostDraw():Void
	{
		if (!recording) return;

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
			stopEncoding();
			return;
		}
		if (img == null || img.buffer == null) return;

		// 掉帧补偿：这一帧实际代表了多久，就按帧率补几份，视频时长才不会被掉帧吃掉
		var now:Float = haxe.Timer.stamp();
		var want:Int = 1;
		if (lastStamp > 0)
		{
			var dt:Float = now - lastStamp;
			if (dt > 1.6 / fps)
			{
				want = Std.int(dt * fps + 0.5);
				if (want < 1) want = 1;
				if (want > 4) want = 4;
			}
		}
		lastStamp = now;

		if (ClientPrefs.data.oldFFmpegMode)
		{
			saveFrame(img, frameIndex);
			frameIndex++;
			frame++;
		}
		else
		{
			var bytes = img.buffer.data.buffer;
			if (bytes == null) return;
			if (process == null)
			{
				if (!startFfmpeg(img.width, img.height))
				{
					stopEncoding();
					return;
				}
			}
			for (k in 0...want) pushFrame(bytes);
			frame += want;
		}

		var rate:Float = ClientPrefs.data.renderGCRate;
		if (rate > 0)
		{
			gcAccum += 1.0 / (fps > 0 ? fps : 60);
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
	static function pushFrame(src:haxe.io.Bytes):Void
	{
		if (src == null) return;
		if (wqLock == null) wqLock = new sys.thread.Mutex();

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

	/** 经典模式收尾：用存下来的图片合成 mp4 */
	static function encodeFrames():Void
	{
		if (frameDir.length < 1 || frameIndex < 1) return;
		var enc:String = ClientPrefs.data.vidEncoder;
		if (enc == null || enc.length < 1) enc = 'libx264';
		var bitrate:Int = Std.int(ClientPrefs.data.renderBitrate * 1000000);
		if (bitrate < 100000) bitrate = 100000;
		var ext:String = ClientPrefs.data.lossless ? 'png' : 'jpg';
		var args:Array<String> = [
			'-hide_banner', '-loglevel', 'error', '-y',
			'-framerate', Std.string(Std.int(Math.max(1, fps))),
			'-i', frameDir + '%06d.' + ext,
			'-vf', 'scale=trunc(iw/2)*2:trunc(ih/2)*2',
			'-c:v', enc,
			'-b:v', Std.string(bitrate),
			'-pix_fmt', 'yuv420p',
			tempFile
		];
		try
		{
			var pr:Process = new Process('ffmpeg', args);
			try pr.exitCode(true) catch (e:Dynamic) {};
			try pr.close() catch (e:Dynamic) {};
		}
		catch (e:Dynamic)
		{
			lastError = '合成失败：' + Std.string(e);
		}
		// 图片合成完就没用了
		try
		{
			var names:Array<String> = FileSystem.readDirectory(frameDir);
			for (n in names) FileSystem.deleteFile(frameDir + n);
			FileSystem.deleteDirectory(frameDir);
		}
		catch (e:Dynamic) {}
		frameDir = '';
	}

	/** 停下抓帧并把编码器收尾；此时文件还叫 .tmp.mp4，等玩家决定 */
	public static function stopEncoding():Void
	{
		if (!recording && !armed) return;
		recording = false;
		armed = false;
		finished = true;

		if (hooked)
		{
			hooked = false;
			try FlxG.signals.postDraw.remove(onPostDraw) catch (e:Dynamic) {};
			try FlxG.signals.preStateSwitch.remove(onStateSwitch) catch (e:Dynamic) {};
		}

		#if cpp
		writerAlive = false;
		if (wqLock != null)
		{
			var guard:Int = 0;
			while (guard < 400)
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

		if (process != null)
		{
			try process.stdin.close() catch (e:Dynamic) {};
			try process.exitCode(true) catch (e:Dynamic) {};
			try process.close() catch (e:Dynamic) {};
			process = null;
		}

		if (ClientPrefs.data.oldFFmpegMode) encodeFrames();

		FlxG.autoPause = ClientPrefs.data.autoPause;
		trace('[record] stopped frames=' + frame + ' dropped=' + droppedFrames + ' -> ' + tempFile);
	}

	/** 回车：保存成正式文件（v260：录制模式先合音轨，渲染模式不碰） */
	public static function commit():Void
	{
		if (tempFile.length > 0 && FileSystem.exists(tempFile))
		{
			try
			{
				if (FileSystem.exists(outFile)) FileSystem.deleteFile(outFile);

				var muxed:String = null;
				if (ClientPrefs.data.recordAudio && songRef.length > 0)
					muxed = muxAudio(tempFile, outFile);

				if (muxed != null && FileSystem.exists(muxed))
				{
					try FileSystem.deleteFile(tempFile) catch (e:Dynamic) {};
					if (muxed != outFile) FileSystem.rename(muxed, outFile);
					trace('[record] saved +audio -> ' + outFile);
				}
				else
				{
					FileSystem.rename(tempFile, outFile);
					trace('[record] saved (no audio) -> ' + outFile);
				}
			}
			catch (e:Dynamic)
			{
				lastError = '保存失败：' + Std.string(e);
				trace('[record] ' + lastError);
			}
		}
		cleanupTemp();
	}

	/* ================= v260：录制模式合音轨 =================
	 * 录制模式是实时 1:1 的（不接管时间轴、按真实时间补帧），所以视频时间轴
	 * 就等于歌曲时间轴，这里直接把这首歌的 Inst/Voices 合成上去，天然对齐，
	 * 不需要采集系统声音。渲染模式（RenderRecorder）时间轴是变速的，永远不加。
	 * 视频流用 -c:v copy 直通，不重编码，几分钟的录像两三秒合完。
	 */

	/** 找到这首歌某个音频文件的真实路径：先找 mods，再找 assets */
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

	/** 合成成功返回新的临时文件路径，失败/没音频返回 null（调用方保留无声原片） */
	static function muxAudio(video:String, out:String):Null<String>
	{
		var inst:String = findSongAudio(songRef, 'Inst');
		if (inst == null) return null;   // 连 Inst 都没有的歌，保持无声

		var audioIns:Array<String> = [inst];
		// 人声可能是 Voices / Voices-Player / Voices-Opponent，有几个收几个
		for (k in ['Voices', 'Voices-Player', 'Voices-Opponent'])
		{
			var p:String = findSongAudio(songRef, k);
			if (p != null) audioIns.push(p);
		}

		var tmp:String = out + '.mux.mp4';
		try { if (FileSystem.exists(tmp)) FileSystem.deleteFile(tmp); } catch (e:Dynamic) {};

		var args:Array<String> = ['-hide_banner', '-loglevel', 'error', '-y', '-i', video];
		for (p in audioIns) { args.push('-i'); args.push(p); }

		if (audioIns.length == 1)
		{
			// 只有 Inst：不做混音，直接映射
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
				trace('[record] audio mux failed code=' + code);
				return null;
			}
			return tmp;
		}
		catch (e:Dynamic)
		{
			lastError = '音频合成失败：' + Std.string(e);
			trace('[record] ' + lastError);
			return null;
		}
	}

	/** ESC：丢弃 */
	public static function discard():Void
	{
		cleanupTemp();
		trace('[record] discarded');
	}

	static function cleanupTemp():Void
	{
		if (tempFile.length > 0)
		{
			try
			{
				if (FileSystem.exists(tempFile)) FileSystem.deleteFile(tempFile);
			}
			catch (e:Dynamic) {}
		}
		if (frameDir.length > 0)
		{
			try
			{
				var names:Array<String> = FileSystem.readDirectory(frameDir);
				for (n in names) FileSystem.deleteFile(frameDir + n);
				FileSystem.deleteDirectory(frameDir);
			}
			catch (e:Dynamic) {}
		}
		frameDir = '';
		frameIndex = 0;
	}

	static function onStateSwitch():Void
	{
		// 中途换 state（退出到菜单、重开谱面）：录像没有结尾，直接丢掉
		if (recording || armed)
		{
			stopEncoding();
			discard();
		}
	}

	public static function end():Void
	{
		stopEncoding();
		discard();
	}
}