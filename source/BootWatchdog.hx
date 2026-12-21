package;

import flixel.FlxG;

/**
 * 启动看门狗。
 * 开场动画 / 标题页这类"没有异常、没有未响应、就是不动"的卡死，异常捕获抓不到，
 * 只能在上层按状态超时兜底：任何启动状态停留过久就强制推进到下一环，并写日志。
 * 只对启动链生效，游戏内状态一律不碰。
 */
class BootWatchdog
{
	public static var enabled:Bool = true;

	// 阈值（秒）——给足正常加载时间，只在明显卡死时介入
	public static var initTimeout:Float = 10;
	public static var startupTimeout:Float = 35;
	public static var flashingTimeout:Float = 90;

	static var currentState:String = '';
	static var stateTime:Float = 0;
	static var handled:Bool = false;

	public static function tick():Void
	{
		if (!enabled || FlxG.state == null) return;

		var name:String = Type.getClassName(Type.getClass(FlxG.state));
		if (name == null) name = 'null';

		var dt:Float = FlxG.elapsed;
		if (dt < 0 || dt > 1) dt = 1 / 60;

		if (name != currentState)
		{
			currentState = name;
			stateTime = 0;
			handled = false;
			BootLog.log('state', name);
		}
		else
		{
			stateTime += dt;
		}

		if (handled) return;

		switch (name)
		{
			case 'InitState':
				if (stateTime > initTimeout)
					force('InitState 停留 ' + Std.int(stateTime) + 's，强制进开场', goToStartup);
			case 'StartupState':
				if (stateTime > startupTimeout)
					force('StartupState 停留 ' + Std.int(stateTime) + 's，强制进标题页', goToTitle);
			case 'FlashingState':
				if (stateTime > flashingTimeout)
				{
					handled = true;
					FlashingState.leftState = true;
					run('FlashingState 超时，自动确认警告页', goToTitle);
				}
		}
	}

	// flixel 5.6 起 switchState 接的是「返回新实例的函数」，这里统一用工厂函数，类型最稳
	static function goToStartup():Void
		FlxG.switchState(() -> new StartupState());

	static function goToTitle():Void
		FlxG.switchState(() -> new TitleState());

	static function force(reason:String, action:Void->Void):Void
	{
		handled = true;
		run(reason, action);
	}

	static function run(reason:String, action:Void->Void):Void
	{
		BootLog.log('watchdog', reason);
		try
		{
			action();
		}
		catch (e:Dynamic)
		{
			BootLog.log('watchdog', '强制切换失败: ' + Std.string(e));
		}
	}
}