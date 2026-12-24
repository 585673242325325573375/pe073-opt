package substates;

import flixel.FlxSubState;
import backend.LiveRecorder;
import backend.Lang;
import states.PlayState;

/**
 * v208：录制结束后的保存询问。
 * 回车 = 保存，ESC = 丢弃。关闭后把 PlayState 的收尾流程接上。
 */
class RecordSavePrompt extends FlxSubState
{
	var canInput:Bool = false;

	override function create():Void
	{
		super.create();

		var bg:FlxSprite = new FlxSprite(0, 0).makeGraphic(FlxG.width, FlxG.height, 0xFF000000);
		bg.scrollFactor.set();
		bg.alpha = 0.78;
		add(bg);

		var title:String = Lang.isEn() ? 'Save this recording?' : '是否保存这段录像？';
		var sub:String = Lang.isEn()
			? 'ENTER = save    ESC = discard'
			: '回车 = 保存        ESC = 不保存';

		var t1:FlxText = new FlxText(0, FlxG.height * 0.42, FlxG.width, title, 32);
		t1.setFormat(null, 32, 0xFFFFFFFF, 'center');
		t1.scrollFactor.set();
		add(t1);

		var t2:FlxText = new FlxText(0, t1.y + 56, FlxG.width, sub, 22);
		t2.setFormat(null, 22, 0xFFB0B0B0, 'center');
		t2.scrollFactor.set();
		add(t2);

		var info:String = LiveRecorder.outFile;
		if (info != null && info.length > 0)
		{
			var t3:FlxText = new FlxText(0, t2.y + 44, FlxG.width, info, 14);
			t3.setFormat(null, 14, 0xFF808080, 'center');
			t3.scrollFactor.set();
			add(t3);
		}

		// 留半秒缓冲，避免结算那一帧的按键顺带把弹窗点掉
		canInput = false;
		new FlxTimer().start(0.35, function(tmr:FlxTimer) {
			canInput = true;
		});
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (!canInput) return;

		if (FlxG.keys.justPressed.ENTER)
		{
			canInput = false;
			try FlxG.sound.play(Paths.sound('confirmMenu')) catch (e:Dynamic) {};
			LiveRecorder.commit();
			close();
		}
		else if (FlxG.keys.justPressed.ESCAPE)
		{
			canInput = false;
			try FlxG.sound.play(Paths.sound('cancelMenu')) catch (e:Dynamic) {};
			LiveRecorder.discard();
			close();
		}
	}

	override function close():Void
	{
		super.close();
		if (PlayState.instance != null) PlayState.instance.resumeFinishSong();
	}
}