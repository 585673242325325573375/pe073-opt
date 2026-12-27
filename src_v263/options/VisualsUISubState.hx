package options;

import objects.Note;
import objects.StrumNote;
import objects.Alphabet;
import backend.Lang;

class VisualsUISubState extends BaseOptionsMenu
{
	var noteOptionID:Int = -1;
	var notes:FlxTypedGroup<StrumNote>;
	var notesTween:Array<FlxTween> = [];
	var noteY:Float = 90;
	public function new()
	{
		title = 'Visuals and UI';
		rpcTitle = 'Visuals & UI Settings Menu'; //for Discord Rich Presence

		// for note skins
		notes = new FlxTypedGroup<StrumNote>();
		for (i in 0...Note.colArray.length)
		{
			var note:StrumNote = new StrumNote(370 + (560 / Note.colArray.length) * i, -200, i, 0);
			note.centerOffsets();
			note.centerOrigin();
			note.playAnim('static');
			notes.add(note);
		}

		// options

		var noteSkins:Array<String> = Mods.mergeAllTextsNamed('images/noteSkins/list.txt');
		if(noteSkins.length > 0)
		{
			if(!noteSkins.contains(ClientPrefs.data.noteSkin))
				ClientPrefs.data.noteSkin = ClientPrefs.defaultData.noteSkin; //Reset to default if saved noteskin couldnt be found

			noteSkins.insert(0, ClientPrefs.defaultData.noteSkin); //Default skin always comes first
			var option:Option = new Option('Note Skins:',
				"Select your prefered Note skin.",
				'noteSkin',
				'string',
				noteSkins);
			addOption(option);
			option.onChange = onChangeNoteSkin;
			noteOptionID = optionsArray.length - 1;
		}
		
		var noteSplashes:Array<String> = Mods.mergeAllTextsNamed('images/noteSplashes/list.txt');
		if(noteSplashes.length > 0)
		{
			if(!noteSplashes.contains(ClientPrefs.data.splashSkin))
				ClientPrefs.data.splashSkin = ClientPrefs.defaultData.splashSkin; //Reset to default if saved splashskin couldnt be found

			noteSplashes.insert(0, ClientPrefs.defaultData.splashSkin); //Default skin always comes first
			var option:Option = new Option('Note Splashes:',
				"Select your prefered Note Splash variation or turn it off.",
				'splashSkin',
				'string',
				noteSplashes);
			addOption(option);
		}

		var option:Option = new Option('Note Splash Opacity',
			'How much transparent should the Note Splashes be.',
			'splashAlpha',
			'percent');
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);

		// v236：无着色器渲染（箭头 / 打击特效 / 喷溅 三层一起关 shader，换合批）
		var option:Option = new Option(Lang.t('opt_note_no_shader'), Lang.t('opt_note_no_shader_desc'), 'noteNoShader', 'bool');
		addOption(option);

		// v253：长条箭头不透明（默认关，开启后长条段不再半透明）
		var option:Option = new Option(Lang.t('opt_solid_sustain'), Lang.t('opt_solid_sustain_desc'), 'solidSustain', 'bool');
		addOption(option);

		// v273：更好的吞噬箭头（JSE 式）—— 从「优化」挪到这里，跟箭头视觉放一起
		var option:Option = new Option(Lang.t('opt_sp_better_swallow'), Lang.t('opt_sp_better_swallow_desc'), 'spBetterSwallow', 'bool');
		addOption(option);

		// v243：血条正上方统计面板（两个独立开关，默认关）
		var option:Option = new Option(Lang.t('opt_nps_panel'), Lang.t('opt_nps_panel_desc'), 'showNpsPanel', 'bool');
		addOption(option);
		var option:Option = new Option(Lang.t('opt_render_stats'), Lang.t('opt_render_stats_desc'), 'showRenderStats', 'bool');
		addOption(option);

		// v199：喷溅总开关（关掉后自己侧、对手侧都不出喷溅）
		var option:Option = new Option(Lang.t('opt_splash_fx'), Lang.t('opt_splash_fx_desc'), 'splashFx', 'bool');
		addOption(option);

		// v277：更好的长条特效（JSE 式长按持续喷溅，普通 / 超级性能两档通用）
		var option:Option = new Option(Lang.t('opt_sp_better_hold_splash'), Lang.t('opt_sp_better_hold_splash_desc'), 'spBetterHoldSplash', 'bool');
		addOption(option);

		// v294：喷溅不透明（开 = 普通喷溅与长条喷溅都 alpha 1；关 = 两者都半透明，长条跟普通喷溅同档）
		var option:Option = new Option(Lang.t('opt_splash_opaque'), Lang.t('opt_splash_opaque_desc'), 'splashOpaque', 'bool');
		addOption(option);

		var option:Option = new Option('Hide HUD',
			'If checked, hides most HUD elements.',
			'hideHud',
			'bool');
		addOption(option);
		
		var option:Option = new Option('Detailed Results Display',
			'If checked, the detailed stats (Hits, Combo, Perfect/Sick/Good/Bad/Shit/Miss, NPS) are shown on the left side of the screen. Off by default.',
			'showDetailHud',
			'bool');
		addOption(option);
		
		var option:Option = new Option('Show Memory Usage',
			'If checked, the second line of the FPS panel (the Memory line, right under FPS) turns into "Memory:540.14MB / 1.14GB": current heap usage first, this song peak after the slash. Off by default.',
			'showMemoryHud',
			'bool');
		addOption(option);
		
		var option:Option = new Option('Rating Popup',
			'Toggle the rating popup ("PERFECT" etc). On = show, Off = hide.',
			'showRatingPopup',
			'bool');
		addOption(option);
		
		var option:Option = new Option('Combo Popup',
			'Toggle the combo art and the combo number. On = show, Off = hide.',
			'showComboText',
			'bool');
		addOption(option);
		
		var option:Option = new Option('Combo Shows Total Notes',
			'ON (auto-play only): combo counts your notes + opponent notes, and opponent-only moments pop the combo number without a rating icon. OFF: vanilla behaviour (combo = your notes only). Hand play is never affected.',
			'comboWithOpponent',
			'bool');
		addOption(option);
		
		var option:Option = new Option('All Notes',
			'Toggle drawing all notes (arrows). On = show, Off = hide everything.',
			'showNotes',
			'bool');
		addOption(option);
		
		var option:Option = new Option('Time Bar:',
			"What should the Time Bar display?",
			'timeBarType',
			'string',
			['Time Left', 'Time Elapsed', 'Song Name', 'Disabled']);
		addOption(option);

		var option:Option = new Option('Flashing Lights',
			"Uncheck this if you're sensitive to flashing lights!",
			'flashing',
			'bool');
		addOption(option);

		var option:Option = new Option('Camera Zooms',
			"If unchecked, the camera won't zoom in on a beat hit.",
			'camZooms',
			'bool');
		addOption(option);

		var option:Option = new Option('Score Text Zoom on Hit',
			"If unchecked, disables the Score text zooming\neverytime you hit a note.",
			'scoreZoom',
			'bool');
		addOption(option);

		var option:Option = new Option('Health Bar Opacity',
			'How much transparent should the health bar and icons be.',
			'healthBarAlpha',
			'percent');
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);
		
		#if !mobile
		var option:Option = new Option('FPS Counter',
			'If unchecked, hides FPS Counter.',
			'showFPS',
			'bool');
		addOption(option);
		option.onChange = onChangeFPSCounter;
		#end
		
		var option:Option = new Option('Pause Screen Song:',
			"What song do you prefer for the Pause Screen?",
			'pauseMusic',
			'string',
			['None', 'Breakfast', 'Tea Time']);
		addOption(option);
		option.onChange = onChangePauseMusic;
		
		#if CHECK_FOR_UPDATES
		var option:Option = new Option('Check for Updates',
			'On Release builds, turn this on to check for updates when you start the game.',
			'checkForUpdates',
			'bool');
		addOption(option);
		#end

		#if DISCORD_ALLOWED
		var option:Option = new Option('Discord Rich Presence',
			"Uncheck this to prevent accidental leaks, it will hide the Application from your \"Playing\" box on Discord",
			'discordRPC',
			'bool');
		addOption(option);
		#end

		var option:Option = new Option('Combo Stacking',
			"If unchecked, Ratings and Combo won't stack, saving on System Memory and making them easier to read",
			'comboStacking',
			'bool');
		addOption(option);

		super();
		add(notes);
	}

	override function changeSelection(change:Int = 0)
	{
		super.changeSelection(change);
		
		if(noteOptionID < 0) return;

		for (i in 0...Note.colArray.length)
		{
			var note:StrumNote = notes.members[i];
			if(notesTween[i] != null) notesTween[i].cancel();
			if(curSelected == noteOptionID)
				notesTween[i] = FlxTween.tween(note, {y: noteY}, Math.abs(note.y / (200 + noteY)) / 3, {ease: FlxEase.quadInOut});
			else
				notesTween[i] = FlxTween.tween(note, {y: -200}, Math.abs(note.y / (200 + noteY)) / 3, {ease: FlxEase.quadInOut});
		}
	}

	var changedMusic:Bool = false;
	function onChangePauseMusic()
	{
		if(ClientPrefs.data.pauseMusic == 'None')
			FlxG.sound.music.volume = 0;
		else
			FlxG.sound.playMusic(Paths.music(Paths.formatToSongPath(ClientPrefs.data.pauseMusic)));

		changedMusic = true;
	}

	function onChangeNoteSkin()
	{
		notes.forEachAlive(function(note:StrumNote) {
			changeNoteSkin(note);
			note.centerOffsets();
			note.centerOrigin();
		});
	}

	function changeNoteSkin(note:StrumNote)
	{
		var skin:String = Note.defaultNoteSkin;
		var customSkin:String = skin + Note.getNoteSkinPostfix();
		if(Paths.fileExists('images/$customSkin.png', IMAGE)) skin = customSkin;

		note.texture = skin; //Load texture and anims
		note.reloadNote();
		note.playAnim('static');
	}

	override function destroy()
	{
		if(changedMusic && !OptionsState.onPlayState) FlxG.sound.playMusic(Paths.music('freakyMenu'), 1, true);
		super.destroy();
	}

	#if !mobile
	function onChangeFPSCounter()
	{
		if(Main.fpsVar != null)
			Main.fpsVar.visible = ClientPrefs.data.showFPS;
	}
	#end
}
