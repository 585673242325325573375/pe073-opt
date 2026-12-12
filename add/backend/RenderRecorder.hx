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
	public static var frame:Int = 0;
	public static var fps:Float = 60;
	public static var outFile:String = '';
	public static var lastError:String = '';
	public static var finished:Bool = false;

	static var process:Process = null;
	static var wroteFirstFrame:Bool = false;
	static var gcAccum:Float = 0;
	static var savedTimeScale:Float = 1;
	static var hooked:Bool = false;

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
		if (active) return;
		if (!ClientPrefs.data.ffmpegMode) return;

		fps = ClientPrefs.data.targetFPS;
		if (fps < 1) fps = 60;

		active = true;
		frame = 0;
		gcAccum = 0;
		finished = false;
		lastError = '';
		wroteFirstFrame = false;
		process = null;

		// v184：这里必须和视频帧率解耦。以前 loopRate 跟着目标 fps 走（30 帧就节流到 30Hz），
		// 等于把渲染速度又钉回真实时间；现在一律不节流，机器能画多快就画多快，
		// 每画一帧就写一帧进 ffmpeg，视频时长仍由 1/fps 的固定步长决定。
		FlxG.updateFramerate = 1200;
		FlxG.drawFramerate = 1200;
		// v184：固定步长必须关掉。开着的话 FlxGame 会在慢帧里补跑多次 update，
		// 每次 update 推 1/fps 的歌曲时间却只抓一帧图，结果就是「掉帧但没变慢」。
		FlxG.fixedTimestep = false;
		// 慢帧时别让 FlxG.elapsed 被 maxElapsed 截断，否则补间会偷偷卡一下
		savedMaxElapsed = FlxG.maxElapsed;
		FlxG.maxElapsed = 1.0;
		FlxG.autoPause = false;
		savedTimeScale = FlxG.timeScale;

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
		trace('[render] begin fps=' + fps + ' -> ' + outFile);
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

		try
		{
			process.stdin.writeBytes(bytes, 0, bytes.length);
			process.stdin.flush();
		}
		catch (e:Dynamic)
		{
			lastError = '写入 ffmpeg 失败：' + Std.string(e);
			end();
			return;
		}

		wroteFirstFrame = true;
		frame++;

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

	static function onStateSwitch():Void
	{
		end();
	}

	public static function end():Void
	{
		finished = true;
		if (!hooked)
		{
			active = false;
			return;
		}
		hooked = false;
		active = false;

		try FlxG.signals.postDraw.remove(onPostDraw) catch (e:Dynamic) {};
		try FlxG.signals.preStateSwitch.remove(onStateSwitch) catch (e:Dynamic) {};
		FlxG.autoPause = ClientPrefs.data.autoPause;

		// 还原固定步长与帧率上限：不还原的话渲染结束后整个游戏会一直跑在渲染用的帧率上
		FlxG.fixedTimestep = false;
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
		trace('[render] done, frames=' + frame + ' -> ' + outFile);
		if (startStamp > 0)
		{
			var wall:Float = haxe.Timer.stamp() - startStamp;
			var videoSec:Float = frame / (fps > 0 ? fps : 60);
			trace('[render] wall=' + Std.int(wall) + 's video=' + Std.int(videoSec) + 's avgFPS='
				+ (wall > 0 ? Std.int(frame / wall) : 0) + ' (目标 ' + Std.int(fps) + ')');
		}
	}
}