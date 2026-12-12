package substates;

import backend.Lang;
import options.Option;

/**
 * 数字输入弹窗：设置页里对着「同屏物量上限」「跳读每帧预算」这类数字项按回车即打开。
 * 直接敲数字键输入，回车确认写回，ESC 取消。左右键加减仍然照旧可用。
 */
class NumberInputSubstate extends MusicBeatSubstate
{
	var opt:Option;
	var onDone:Float->Void;
	var buf:String = '';
	var valueText:FlxText;
	var hintText:FlxText;
	var titleText:FlxText;
	var bgSpr:FlxSprite;
	var maxLen:Int = 8;
	var skipFrames:Int = 2;   // 吞掉打开这一帧的回车，避免刚开就确认

	public function new(option:Option, onDone:Float->Void)
	{
		super();
		this.opt = option;
		this.onDone = onDone;

		var cv:Dynamic = option.getValue();
		var curF:Float = (cv == null) ? 0 : cv;
		if (curF == Math.ffloor(curF)) buf = Std.string(Std.int(curF));
		else buf = Std.string(curF);

		bgSpr = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		bgSpr.scale.set(FlxG.width, FlxG.height);
		bgSpr.updateHitbox();
		bgSpr.alpha = 0.72;
		bgSpr.scrollFactor.set();
		add(bgSpr);

		titleText = new FlxText(0, FlxG.height * 0.26, FlxG.width, option.name, 30);
		titleText.setFormat(Paths.font('vcr.ttf'), 30, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		titleText.scrollFactor.set();
		add(titleText);

		valueText = new FlxText(0, FlxG.height * 0.38, FlxG.width, buf + '_', 64);
		valueText.setFormat(Paths.font('vcr.ttf'), 64, 0xFFFFD34D, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		valueText.borderSize = 3;
		valueText.scrollFactor.set();
		add(valueText);

		var hint:String = Lang.isEn()
			? 'Type digits, ENTER = OK, ESC = CANCEL, BACKSPACE = delete'
			: '数字键输入　回车确认　ESC 取消　退格删除';
		hintText = new FlxText(0, FlxG.height * 0.56, FlxG.width, hint, 20);
		hintText.setFormat(Paths.font('vcr.ttf'), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		hintText.alpha = 0.85;
		hintText.scrollFactor.set();
		add(hintText);
	}

	function refresh():Void
	{
		if (valueText != null) valueText.text = buf + '_';
	}

	function confirm():Void
	{
		var v:Float = 0;
		if (buf.length > 0)
		{
			var parsed:Null<Float> = Std.parseFloat(buf);
			if (parsed != null && !Math.isNaN(parsed)) v = parsed;
		}
		if (onDone != null) onDone(v);
		close();
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (skipFrames > 0)
		{
			skipFrames--;
			return;
		}

		if (FlxG.keys.justPressed.ESCAPE)
		{
			close();
			return;
		}
		if (FlxG.keys.justPressed.BACKSPACE)
		{
			if (buf.length > 0) buf = buf.substr(0, buf.length - 1);
			refresh();
			return;
		}
		if (FlxG.keys.justPressed.ENTER || FlxG.keys.justPressed.NUMPADENTER)
		{
			confirm();
			return;
		}

		var d:Int = -1;
		if (FlxG.keys.justPressed.ZERO || FlxG.keys.justPressed.NUMPADZERO) d = 0;
		else if (FlxG.keys.justPressed.ONE || FlxG.keys.justPressed.NUMPADONE) d = 1;
		else if (FlxG.keys.justPressed.TWO || FlxG.keys.justPressed.NUMPADTWO) d = 2;
		else if (FlxG.keys.justPressed.THREE || FlxG.keys.justPressed.NUMPADTHREE) d = 3;
		else if (FlxG.keys.justPressed.FOUR || FlxG.keys.justPressed.NUMPADFOUR) d = 4;
		else if (FlxG.keys.justPressed.FIVE || FlxG.keys.justPressed.NUMPADFIVE) d = 5;
		else if (FlxG.keys.justPressed.SIX || FlxG.keys.justPressed.NUMPADSIX) d = 6;
		else if (FlxG.keys.justPressed.SEVEN || FlxG.keys.justPressed.NUMPADSEVEN) d = 7;
		else if (FlxG.keys.justPressed.EIGHT || FlxG.keys.justPressed.NUMPADEIGHT) d = 8;
		else if (FlxG.keys.justPressed.NINE || FlxG.keys.justPressed.NUMPADNINE) d = 9;

		if (d >= 0)
		{
			if (buf.length < maxLen)
			{
				if (buf == '0') buf = '';
				buf += Std.string(d);
				refresh();
			}
			return;
		}

		if (FlxG.keys.justPressed.PERIOD && buf.length > 0 && buf.indexOf('.') < 0)
		{
			buf += '.';
			refresh();
		}
	}
}
