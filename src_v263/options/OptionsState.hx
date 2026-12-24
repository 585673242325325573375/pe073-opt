package options;

import states.MainMenuState;
import backend.StageData;
import backend.Lang;

class OptionsState extends MusicBeatState
{
	var options:Array<String> = ['Note Colors', 'Controls', 'Adjust Delay and Combo', 'Graphics', 'Visuals and UI', 'Gameplay', 'Optimizations', 'Rendering mode', 'Record mode'];
	private var grpOptions:FlxTypedGroup<Alphabet>;
	private static var curSelected:Int = 0;
	public static var menuBG:FlxSprite;
	public static var onPlayState:Bool = false;

	function openSelectedSubstate(label:String) {
		switch(label) {
			case 'Note Colors':
				openSubState(new options.NotesSubState());
			case 'Controls':
				openSubState(new options.ControlsSubState());
			case 'Graphics':
				openSubState(new options.GraphicsSettingsSubState());
			case 'Visuals and UI':
				openSubState(new options.VisualsUISubState());
			case 'Gameplay':
				openSubState(new options.GameplaySettingsSubState());
			case 'Optimizations':
				openSubState(new options.OptimizationSettingsSubState());
			case 'Rendering mode':
				openSubState(new options.RenderSettingsSubState());
			case 'Record mode':
				openSubState(new options.RecordSettingsSubState());
			case 'Adjust Delay and Combo':
				MusicBeatState.switchState(new options.NoteOffsetState());
		}
	}

	var selectorLeft:Alphabet;
	var selectorRight:Alphabet;

	override function create() {
		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Options Menu", null);
		#end

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.color = 0xFFea71fd;
		bg.updateHitbox();

		bg.screenCenter();
		add(bg);

		Alphabet.zhBlackText = false; //主界面保持白字
		Alphabet.zhFontAll = true;    //中文语言下英文/数字也用中文 TTF，与中文统一字体
		grpOptions = new FlxTypedGroup<Alphabet>();
		add(grpOptions);

		// v187：设置主界面共 8 项，原来行距 100 会超出屏幕，改成 66 并整体缩小字号，
		// 这样一屏能完整看到 8 项，不用滚动
		// v208：加了「录制模式」变 9 项，行距收到 58、字号 0.6，一屏仍然装得下
		var rowH:Float = 58;
		var textScale:Float = 0.6;
		for (i in 0...options.length)
		{
			var optionText:Alphabet = new Alphabet(0, 0, Lang.tr(options[i]), true);
			optionText.setScale(textScale, textScale);
			optionText.screenCenter();
			optionText.y += (rowH * (i - (options.length / 2))) + rowH * 0.5;
			grpOptions.add(optionText);
		}

		selectorLeft = new Alphabet(0, 0, '>', true);
		selectorLeft.setScale(textScale, textScale);
		add(selectorLeft);
		selectorRight = new Alphabet(0, 0, '<', true);
		selectorRight.setScale(textScale, textScale);
		add(selectorRight);

		// ===== 手机版移植：设置主界面虚拟键 =====
		addVirtualPad('UP_DOWN', 'A_B');

		changeSelection();
		ClientPrefs.saveSettings();

		super.create();
	}

	override function closeSubState() {
		super.closeSubState();
		// 子菜单关掉后虚拟键要重建，否则触摸输入失效
		removeVirtualPad();
		addVirtualPad('UP_DOWN', 'A_B');
		ClientPrefs.saveSettings();
		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Options Menu", null);
		#end
	}

	override function update(elapsed:Float) {
		super.update(elapsed);

		if (controls.UI_UP_P) {
			changeSelection(-1);
		}
		if (controls.UI_DOWN_P) {
			changeSelection(1);
		}

		if (controls.BACK) {
			FlxG.sound.play(Paths.sound('cancelMenu'));
			if(onPlayState)
			{
				StageData.loadDirectory(PlayState.SONG);
				LoadingState.loadAndSwitchState(new PlayState());
				FlxG.sound.music.volume = 0;
			}
			else MusicBeatState.switchState(new MainMenuState());
		}
		else if (controls.ACCEPT) openSelectedSubstate(options[curSelected]);
	}
	
	function changeSelection(change:Int = 0) {
		curSelected += change;
		if (curSelected < 0)
			curSelected = options.length - 1;
		if (curSelected >= options.length)
			curSelected = 0;

		var bullShit:Int = 0;

		for (item in grpOptions.members) {
			item.targetY = bullShit - curSelected;
			bullShit++;

			item.alpha = 0.6;
			if (item.targetY == 0) {
				item.alpha = 1;
				// v187：字号缩到 0.65，箭头跟着缩小并贴近文字
				selectorLeft.x = item.x - 41;
				selectorLeft.y = item.y + (item.height - selectorLeft.height) * 0.5;
				selectorRight.x = item.x + item.width + 10;
				selectorRight.y = item.y + (item.height - selectorRight.height) * 0.5;
			}
		}
		FlxG.sound.play(Paths.sound('scrollMenu'));
	}

	override function destroy()
	{
		Alphabet.zhFontAll = false; //离开设置界面后恢复原位图字体
		ClientPrefs.loadPrefs();
		super.destroy();
	}
}