package substates;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxSubState;
import flixel.addons.ui.FlxUIInputText;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import flixel.input.keyboard.FlxKey;
import backend.Lang;

/**
 * 谱面缓存档案命名 / 重命名对话框（0.7.3 优化包）
 */
class CacheNamingSubstate extends FlxSubState
{
	var input:FlxUIInputText;
	var titleTxt:String;
	var callback:String->Void;

	public function new(title:String, defaultText:String, cb:String->Void)
	{
		super();
		titleTxt = title;
		callback = cb;
		bgColor = 0xB0000000;

		var box:FlxSprite = new FlxSprite().makeGraphic(620, 200, FlxColor.BLACK);
		box.screenCenter();
		add(box);

		var t:FlxText = new FlxText(box.x + 24, box.y + 24, 572, title, 20);
		t.color = FlxColor.WHITE;
		add(t);

		input = new FlxUIInputText(box.x + 24, box.y + 76, 572, defaultText == null ? '' : defaultText, 20, FlxColor.WHITE, 0xFF222222);
		input.maxLength = 48;
		add(input);

		var hint:FlxText = new FlxText(box.x + 24, box.y + 132, 572,
			Lang.t('cn_hint'), 16);
		hint.color = 0xFFAAAAAA;
		add(hint);
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (FlxG.keys.justPressed.ENTER)
		{
			var name:String = input.text == null ? '' : input.text;
			close();
			callback(name);
		}
		else if (FlxG.keys.justPressed.ESCAPE)
			close();
	}
}
