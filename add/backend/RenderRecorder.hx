package backend;

import lime.app.Application;
import lime.math.Rectangle;
import sys.FileSystem;
import sys.io.Process;

/**
 * 渲染模式（第一版）：把当前歌曲逐帧渲染成 MP4。
 *
 * 原理和 JSE / JS Engine 的 Rendering Mode 一致，但时间轴自己接管：
 *   1. 不播放任何音频，歌曲时间由「固定步长」推进：每帧 +1000/fps 毫秒；
 *   2. PlayState.update 的 elapsed 被强制成 1/fps，所有补间/计时器/动画都按同一节奏走；
 *   3. 每帧画完之后用 window.readPixels() 抓游戏区域，直接写进 ffmpeg 的 stdin；
 *   4. ffmpeg 用 rawvideo(rgba) 管道吃数据，边渲边编码，内存占用恒定。
 *
 * 因此渲染速度只取决于机器能画多快，和视频帧率完全无关：
 * 机器快就 30 分钟渲完，机器慢就 3 小时，出来的视频一模一样。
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

	inline public static function step():Float
	{
		return 1.0 / (fps > 0 ? fps : 60);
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

		// 渲染期间不限制引擎自身的帧率上限：能画多快画多快，视频帧率由 fps 决定
		var loopRate:Int = ClientPrefs.data.unlockFPS ? 1200 : Std.int(Math.max(30, fps));
		FlxG.updateFramerate = loopRate;
		FlxG.drawFramerate = loopRate;
		FlxG.fixedTimestep = true;
		FlxG.autoPause = false;
		savedTimeScale = FlxG.timeScale;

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
	}
}