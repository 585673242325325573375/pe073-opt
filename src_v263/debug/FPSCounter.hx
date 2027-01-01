package debug;

import backend.MemoryUtil;
import backend.ClientPrefs;
import backend.RenderRecorder;

import flixel.FlxG;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.system.System;

/**
	The FPS class provides an easy-to-use monitor to display
	the current frame rate of an OpenFL project
**/
class FPSCounter extends TextField
{
	/**
		The current frame rate, expressed using frames-per-second
	**/
	public var currentFPS(default, null):Int;

	/**
		The current memory usage (WARNING: this is NOT your total program memory usage, rather it shows the garbage collector memory)
	**/
	public var memoryMegas(get, never):Float;

	/**
		v183：当前堆占用 / 峰值（字节），显示在 FPS 下面那行「Memory: 当前 / 峰值」。
		v186：采样改由 FPSCounter 自己常驻执行（Main 里那个实例一直在场景里），
		不再依赖 PlayState 推值，所以主菜单、设置页一进来就能显示 当前 / 峰值。
		v189：峰值改为整个进程累计，不再随每首谱面清零（进新谱面不会从 3GB 掉回几百 MB）；
		关闭开关时一并清空，重新打开从当前值重新累计。
	**/
	public static var memCur:Float = 0;
	public static var memPeak:Float = 0;

	/** 下一次采样的时间点（haxe.Timer.stamp 秒），用绝对时间而不是累加 delta，避免时标不同步 */
	private var nextMemSample:Float = 0;

	@:noCompletion private var times:Array<Float>;

	public function new(x:Float = 10, y:Float = 10, color:Int = 0x000000)
	{
		super();

		this.x = x;
		this.y = y;

		currentFPS = 0;
		selectable = false;
		mouseEnabled = false;
		defaultTextFormat = new TextFormat("_sans", 14, color);
		autoSize = LEFT;
		multiline = true;
		text = "FPS: ";

		times = [];
	}

	var deltaTimeout:Float = 0.0;

	// Event Handlers
	private override function __enterFrame(deltaTime:Float):Void
	{
		// prevents the overlay from updating every frame, why would you need to anyways
		if (deltaTimeout > 1000) {
			deltaTimeout = 0.0;
			return;
		}

		final now:Float = haxe.Timer.stamp() * 1000;
		times.push(now);
		while (times[0] < now - 1000) times.shift();

		currentFPS = times.length < FlxG.updateFramerate ? times.length : FlxG.updateFramerate;		
		updateMemory();
		updateText();
		deltaTimeout += deltaTime;
	}

	/**
		v186：常驻内存采样，0.2 秒一次。无论当前在标题、选歌还是谱面都有效，
		所以 `showMemoryHud` 打开后不用先进一次谱面才有数字。
		v189：改用绝对时间戳节流（不受 timeScale / deltaTime 单位影响）；
		峰值全程累计，不再每首谱面清零；关闭开关时清空，重新打开重新累计。
	**/
	function updateMemory():Void
	{
		if (ClientPrefs.data == null || !ClientPrefs.data.showMemoryHud) {
			// 关掉开关就把值清干净，免得重新打开时先闪一下很久以前的旧峰值
			memCur = 0;
			memPeak = 0;
			nextMemSample = 0;
			return;
		}

		final now:Float = haxe.Timer.stamp();
		if (now < nextMemSample) return;
		nextMemSample = now + 0.2;

		final cur:Float = MemoryUtil.usedBytes();
		memCur = cur;
		if (cur > memPeak) memPeak = cur;
	}

	public dynamic function updateText():Void { // so people can override it in hscript
		// 第二行就是 FPS 下面那栏 Memory：开了「内存占用显示」时是 当前 / 峰值，
		// 没开时保持原版单值（当前堆占用），格式和以前一模一样。
		var showPeak:Bool = ClientPrefs.data != null && ClientPrefs.data.showMemoryHud && memPeak > 0;
		var memLine:String = 'Memory: ';
		if (showPeak)
			memLine += MemoryUtil.fmtBytes(memCur) + ' / ' + MemoryUtil.fmtBytes(memPeak);
		else
			memLine += flixel.util.FlxStringUtil.formatBytes(memoryMegas);

		// v318：渲染模式下显示「这次渲染选定的帧率」而不是实际帧率，并在后面挂 (Rendering Mode)，
		// 颜色固定白色（不参与四档判色）—— 跟 JSE 的 ffmpegMode 口径一致。
		var rendering:Bool = (RenderRecorder.active || RenderRecorder.pending) && ClientPrefs.data != null;
		var fpsShown:String = rendering ? Std.string(Std.int(ClientPrefs.data.targetFPS)) : Std.string(currentFPS);
		text = 'FPS: ' + fpsShown
		+ (rendering ? ' (Rendering Mode)' : '')
		+ (MemoryUtil.isGcEnabled ? '' : '  [No GC]')
		+ '\n' + memLine;

		// v317：FPS 颜色改回 JSE 1.51.1 的四档规则（原来只有白/红两色）。
		// 阈值按「帧率上限」算，不是写死 60：上限 ÷4 红、÷3 橙、÷2 黄，其余白；全部是「小于等于」判定。
		final cap:Float = (ClientPrefs.data != null && ClientPrefs.data.framerate > 0)
			? ClientPrefs.data.framerate : (FlxG.drawFramerate > 0 ? FlxG.drawFramerate : 60);
		var newColor:Int = 0xFFFFFFFF;
		if (!rendering)
		{
			if (currentFPS <= cap / 4) newColor = 0xFFFF0000;
			else if (currentFPS <= cap / 3) newColor = 0xFFFF8000;
			else if (currentFPS <= cap / 2) newColor = 0xFFFFFF00;
		}
		if (textColor != newColor) textColor = newColor;
	}

	inline function get_memoryMegas():Float
		return cast(System.totalMemory, UInt);
}
