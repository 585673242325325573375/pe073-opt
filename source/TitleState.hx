package;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.input.keyboard.FlxKey;
import flixel.addons.transition.FlxTransitionableState;
import flixel.addons.transition.TransitionData;
import haxe.Json;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
#if MODS_ALLOWED
import sys.FileSystem;
import sys.io.File;
#end
import options.GraphicsSettingsSubState;
//import flixel.graphics.FlxGraphic;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.frames.FlxFrame;
import flixel.group.FlxGroup;
import flixel.input.gamepad.FlxGamepad;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.sound.FlxSound;
import flixel.system.ui.FlxSoundTray;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import flixel.util.FlxTimer;
import openfl.Assets;

#if VIDEOS_ALLOWED
import VideoSprite;
#end

using StringTools;
typedef TitleData =
{

	titlex:Float,
	titley:Float,
	startx:Float,
	starty:Float,
	gfx:Float,
	gfy:Float,
	backgroundSprite:String,
	bpm:Int,
	endY:Float,
}
class TitleState extends MusicBeatState
{
	public static var muteKeys:Array<FlxKey> = [FlxKey.ZERO];
	public static var volumeDownKeys:Array<FlxKey> = [FlxKey.NUMPADMINUS, FlxKey.MINUS];
	public static var volumeUpKeys:Array<FlxKey> = [FlxKey.NUMPADPLUS, FlxKey.PLUS];

	public static var initialized:Bool = false;

	public static var sarcasmEgg:String;
	public var inCutscene:Bool = false;
	var canPause:Bool = true;
	var date:Date = Date.now();

	final sarcasmKeys:Array<String> = [
		'ANNOUNCER'
	];
	final allowedKeys:String = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
	final allowedShit = ~/^[ABCDEFGHIJKLMNOPQRSTUVWXYZ]+$/;
	var sarcasmKeysBuffer:String = '';

	var blackScreen:FlxSprite;
	var credGroup:FlxGroup;
	var credTextShit:Alphabet;
	var textGroup:FlxGroup;
	var ngSpr:FlxSprite;
	
	var titleTextColors:Array<FlxColor> = [0xFF33FFFF, 0xFF3333CC];
	var titleTextAlphas:Array<Float> = [1, .64];

	var curWacky:Array<String> = [];

	var wackyImage:FlxSprite;

	var mustUpdate:Bool = false;

	public static var titleJSON:TitleData;

	public static var updateVersion:String = '';

	override public function create():Void
	{
		BootLog.log('TitleState', 'create 开始');
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();

		MusicBeatState.windowNameSuffix = " - Title Screen";
		// ???
		MusicBeatState.windowNameSuffix = "";

		try {
			var baseTitle:String = Assets.getText(Paths.txt("windowTitleBase", "preload"));
			if (baseTitle != null && baseTitle.length > 0) MusicBeatState.windowNamePrefix = baseTitle;
		} catch (e:Dynamic) {
			BootLog.log('TitleState', 'windowTitleBase 读取失败，保留默认窗口名: ' + Std.string(e));
		}

		curWacky = FlxG.random.getObject(getIntroTextShit());
		if (curWacky == null || curWacky.length < 2) curWacky = ['Friday', 'Night'];

		// DEBUG BULLSHIT

		swagShader = new ColorSwap();
		super.create();

		#if (CHECK_FOR_UPDATES)
		if(ClientPrefs.checkForUpdates && !closedState && !Main.askedToUpdate) {
			trace('checking for update');
			var http = new haxe.Http("https://raw.githubusercontent.com/JordanSantiagoYT/FNF-JS-Engine/main/THECHANGELOG.md");
			var returnedData:Array<String> = [];

			http.onData = function (data:String)
			{
    				var versionEndIndex:Int = data.indexOf(';');
    				returnedData[0] = data.substring(0, versionEndIndex);

    				// Extract the changelog after the version number
    				returnedData[1] = data.substring(versionEndIndex + 1, data.length);
				updateVersion = returnedData[0];
				final curVersion:String = MainMenuState.psychEngineJSVersion.trim();
				final cleanVersion:String = curVersion.split(" (")[0]; // Removes everything after " ("
				trace(cleanVersion);
				trace('version online: ' + updateVersion + ', your version: ' + cleanVersion);
				if(updateVersion != cleanVersion) {
					trace('versions arent matching!');
					OutdatedState.currChanges = returnedData[1];
					mustUpdate = true;
					Main.askedToUpdate = true;
				}
				if(updateVersion == curVersion) {
					trace('the versions match!');
				}
			}

			http.onError = function (error) {
				trace('error: $error');
			}

			http.request();
		}
		#end

		Highscore.load();

		// IGNORE THIS!!!
		titleJSON = loadTitleJSON();

		if(!initialized)
		{
			if(FlxG.save.data != null && FlxG.save.data.fullscreen)
			{
				FlxG.fullscreen = FlxG.save.data.fullscreen;
			}
			persistentUpdate = true;
			persistentDraw = true;
		}

		if (FlxG.save.data.weekCompleted != null)
		{
			StoryMenuState.weekCompleted = FlxG.save.data.weekCompleted;
		}

		FlxG.mouse.visible = false;
		#if FREEPLAY
		FlxG.switchState(FreeplayState.new);
		#elseif CHARTING
		FlxG.switchState(ChartingState.new);
		#else
		if(FlxG.save.data.flashing == null && !FlashingState.leftState) {
			FlxTransitionableState.skipNextTransIn = true;
			FlxTransitionableState.skipNextTransOut = true;
			FlxG.switchState(FlashingState.new);
		} else {
			if (initialized)
				safeStartIntro();
			else
			{
				new FlxTimer().start(1, function(tmr:FlxTimer)
				{
					if (FlxG.state == this) safeStartIntro();
				});
			}
		}
		#end

		armIntroBailout();
		BootLog.log('TitleState', 'create 结束，菜单音乐=' + (FlxG.sound.music != null ? '已加载' : '未加载'));
	}

	// startIntro 里全是资源加载，任何一处缺失都不该把整页打死
	function safeStartIntro():Void
	{
		try {
			startIntro();
		} catch (e:Dynamic) {
			BootLog.log('TitleState', 'startIntro 异常，直接跳过 credits: ' + Std.string(e));
			try { skipIntro(); } catch (e2:Dynamic) {}
		}
	}

	// credits 靠 beatHit 推进（要 17 拍）。只要音乐/BPM 有一环不对就永远走不完，
	// 所以再加一层时间兜底：10 秒后强制结束开场，保证标题页一定可见可点。
	var introBailoutArmed:Bool = false;
	function armIntroBailout():Void
	{
		if (introBailoutArmed) return;
		introBailoutArmed = true;
		new FlxTimer().start(10, function(_) {
			if (FlxG.state == this && !skippedIntro) {
				BootLog.log('TitleState', 'credits 10 秒未走完，强制结束开场');
				skipIntro();
			}
		});
	}

	var logoBl:FlxSprite;
	var gfDance:FlxSprite;
	var danceLeft:Bool = false;
	var titleText:FlxSprite;
	var swagShader:ColorSwap = null;

	var wheatley:Bool = false;

	/***************/
    /*    VIDEO    */
	/***************/
	public var vidSprite:VideoSprite = null;
	private function startVideo(name:String, ?library:String = null, ?callback:Void->Void = null, canSkip:Bool = true, loop:Bool = false, playOnLoad:Bool = true)
	{
		#if VIDEOS_ALLOWED
		var foundFile:Bool = false;
		var fileName:String = Paths.video(name, library);

		var insertWhateveryouWantHere:Dynamic = null;
		// for source modders
		insertWhateveryouWantHere = function(){
			if (wheatley)
				throw 'Is anyone there?';
		}

		#if sys
		if (FileSystem.exists(fileName))
		#else
		if (OpenFlAssets.exists(fileName))
		#end
		foundFile = true;

		if (foundFile)
		{
			vidSprite = new VideoSprite(fileName, false, canSkip, loop);

			// Finish callback
			function onVideoEnd()
			{
				Sys.exit(0);
			}
			vidSprite.finishCallback = (callback != null) ? callback.bind() : onVideoEnd;
			vidSprite.onSkip = (callback != null) ? callback.bind() : onVideoEnd;
			add(vidSprite); // not do insert because you were putting it in the back lol

			if (playOnLoad)
				vidSprite.videoSprite.play();
			return vidSprite;
		}
		else {
			FlxG.log.error("Video not found: " + fileName);
			new FlxTimer().start(0.1, function(tmr:FlxTimer) {
				insertWhateveryouWantHere?.bind();
			});
		}
		#else
		FlxG.log.warn('Platform not supported!');
		new FlxTimer().start(0.1, function(tmr:FlxTimer) {
			insertWhateveryouWantHere?.bind(); // idk in case your source modding or whatever the fuck
		});
		#end
		return null;
	}
	function startIntro()
	{
		if (!initialized)
		{
			if (!ClientPrefs.disableAprilFools) 
			{
			#if APRIL_FOOLS
				if (date.getMonth() == 3 && date.getDate() == 1)
				{
					FlxG.sound.playMusic(Paths.music('aprilFools'), 0);
				}
				else if(FlxG.sound.music == null)
				{
					FlxG.sound.playMusic(Paths.music('freakyMenu-' + ClientPrefs.daMenuMusic), 0);
				}
				#else
				if(FlxG.sound.music == null)
				{
					FlxG.sound.playMusic(Paths.music('freakyMenu-' + ClientPrefs.daMenuMusic), 0);
				}
			#end
			} 
			else 
			{
				if(FlxG.sound.music == null)
				{
					FlxG.sound.playMusic(Paths.music('freakyMenu-' + ClientPrefs.daMenuMusic), 0);
				}	
			}
		}

		switch(ClientPrefs.daMenuMusic) // change this if you're making a source mod, like add your own or something
		{
			case 'Mashup' | 'VS Impostor' | 'VS Nonsense V2': 
				Conductor.changeBPM(102);
			case 'Dave & Bambi':
				Conductor.changeBPM(148);
			case 'Dave & Bambi (Old)':
				Conductor.changeBPM(150);
			case 'DDTO+':
				Conductor.changeBPM(120);
			case 'Anniversary':
				Conductor.changeBPM(115);
			case 'Base Game' | 'Default' | 'None' | 'Christmas': // just in case you're not making a source mod & wanna change this
				Conductor.changeBPM(titleJSON.bpm);
			default: // fallback
				Conductor.changeBPM(titleJSON.bpm);
		}
		persistentUpdate = true;

		var bg:FlxSprite = new FlxSprite();

		if (titleJSON.backgroundSprite != null && titleJSON.backgroundSprite.length > 0 && titleJSON.backgroundSprite != "none"){
			bg.loadGraphic(Paths.image(titleJSON.backgroundSprite));
		}else{
			bg.makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		}
		add(bg);

		logoBl = new FlxSprite(titleJSON.titlex, titleJSON.titley);
		logoBl.frames = Paths.getSparrowAtlas('logoBumpin');

		logoBl.antialiasing = ClientPrefs.globalAntialiasing;
		logoBl.animation.addByPrefix('bump', 'logo bumpin', 24, false);
		logoBl.animation.play('bump');
		logoBl.updateHitbox();

		swagShader = new ColorSwap();
		gfDance = new FlxSprite(titleJSON.gfx, titleJSON.gfy);

		gfDance.frames = Paths.getSparrowAtlas('gfDanceTitle');
		gfDance.animation.addByIndices('danceLeft', 'gfDance', [30, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14], "", 24, false);
		gfDance.animation.addByIndices('danceRight', 'gfDance', [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29], "", 24, false);
		gfDance.antialiasing = ClientPrefs.globalAntialiasing;

		add(gfDance);
		gfDance.shader = swagShader.shader;
		add(logoBl);
		logoBl.shader = swagShader.shader;

		titleText = new FlxSprite(titleJSON.startx, titleJSON.starty);
		// 原先这里在 desktop+MODS_ALLOWED 下硬编码读 assets/images/titleEnter.png，
		// 绕过了 Paths 的 mods 覆盖与库映射，图集一旦不在该位置就整页崩。
		// 统一走 Paths.getSparrowAtlas，并做两级降级，保证标题页永远能起来。
		try {
			titleText.frames = Paths.getSparrowAtlas('titleEnter');
		} catch (e:Dynamic) {
			BootLog.log('TitleState', 'titleEnter 图集加载失败，降级: ' + Std.string(e));
			try {
				titleText.loadGraphic(Paths.image('titleEnter'));
			} catch (e2:Dynamic) {
				BootLog.log('TitleState', 'titleEnter 贴图也缺失，用占位块: ' + Std.string(e2));
				titleText.makeGraphic(320, 96, 0x00000000);
			}
		}
		var animFrames:Array<FlxFrame> = [];
		@:privateAccess {
			titleText.animation.findByPrefix(animFrames, "ENTER IDLE");
			titleText.animation.findByPrefix(animFrames, "ENTER FREEZE");
		}
		
		if (animFrames.length > 0) {
			newTitle = true;
			
			titleText.animation.addByPrefix('idle', "ENTER IDLE", 24);
			titleText.animation.addByPrefix('press', ClientPrefs.flashing ? "ENTER PRESSED" : "ENTER FREEZE", 24);
		}
		else {
			newTitle = false;
			
			try {
				titleText.animation.addByPrefix('idle', "Press Enter to Begin", 24);
				titleText.animation.addByPrefix('press', "ENTER PRESSED", 24);
			} catch (e:Dynamic) {
				BootLog.log('TitleState', 'titleEnter 没有可用动画帧，静态显示');
			}
		}
		
		titleText.antialiasing = ClientPrefs.globalAntialiasing;
		try { titleText.animation.play('idle'); } catch (e:Dynamic) {}
		titleText.updateHitbox();
		add(titleText);

		credGroup = new FlxGroup();
		add(credGroup);
		textGroup = new FlxGroup();

		blackScreen = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		credGroup.add(blackScreen);
		// 这块全屏黑幕原本一进标题页就盖在最上层，只有 credits 播到第 17 拍（beatHit）
		// 才会被 skipIntro 移除。一旦菜单音乐/BPM 异常，beatHit 永不触发，玩家看到的就是
		// 「动画播完 → 永久纯黑，帧率和内存还在跳」。默认隐藏，credits 真要出现时再打开。
		blackScreen.visible = false;

		credTextShit = new Alphabet(0, 0, "", true);
		credTextShit.screenCenter();

		credTextShit.visible = false;

		ngSpr = new FlxSprite(0, FlxG.height * 0.52).loadGraphic(Paths.image('newgrounds_logo'));
		add(ngSpr);
		ngSpr.visible = false;
		ngSpr.setGraphicSize(Std.int(ngSpr.width * 0.8));
		ngSpr.updateHitbox();
		ngSpr.screenCenter(X);
		ngSpr.antialiasing = ClientPrefs.globalAntialiasing;

		FlxTween.tween(credTextShit, {y: credTextShit.y + 20}, 2.9, {ease: FlxEase.quadInOut, type: PINGPONG});

		if (initialized)
			skipIntro();
		else
			initialized = true;
	}

	static function defaultTitleJSON():TitleData
	{
		return {
			titlex: -150,
			titley: 1500,
			startx: 100,
			starty: 576,
			gfx: 512,
			gfy: 40,
			backgroundSprite: "",
			bpm: 102,
			endY: -100
		};
	}

	// 标题页所有布局都来自这个 json；读失败会直接空引用崩在 new FlxSprite 上，
	// 所以这里必须兜底而不是裸 Json.parse
	function loadTitleJSON():TitleData
	{
		var out:TitleData = defaultTitleJSON();
		try
		{
			var raw:String = Paths.getTextFromFile('images/gfDanceTitle.json');
			if (raw == null || raw.trim().length == 0)
				throw 'gfDanceTitle.json 为空或不存在';

			var d:Dynamic = Json.parse(raw);
			if (d == null) throw 'gfDanceTitle.json 解析结果为空';

			if (d.titlex != null) out.titlex = d.titlex;
			if (d.titley != null) out.titley = d.titley;
			if (d.startx != null) out.startx = d.startx;
			if (d.starty != null) out.starty = d.starty;
			if (d.gfx != null) out.gfx = d.gfx;
			if (d.gfy != null) out.gfy = d.gfy;
			if (d.backgroundSprite != null) out.backgroundSprite = d.backgroundSprite;
			if (d.bpm != null) out.bpm = d.bpm;
			if (d.endY != null) out.endY = d.endY;

			if (out.bpm <= 0) out.bpm = 102;
			if (out.backgroundSprite == null) out.backgroundSprite = '';
			BootLog.log('TitleState', 'titleJSON 读取成功 bpm=' + out.bpm);
		}
		catch (e:Dynamic)
		{
			BootLog.log('TitleState', 'titleJSON 读取失败，用内置默认值: ' + Std.string(e));
			out = defaultTitleJSON();
		}
		return out;
	}

	function getIntroTextShit():Array<Array<String>>
	{
		var fullText:String = '';
		try {
			fullText = Assets.getText(Paths.txt('introText'));
		} catch (e:Dynamic) {
			BootLog.log('TitleState', 'introText 读取失败: ' + Std.string(e));
		}
		if (fullText == null || fullText.trim().length == 0)
			fullText = 'Friday--Night\nFunkin--Engine\nPsych--0.7.3';

		var firstArray:Array<String> = fullText.split('\n');
		var swagGoodArray:Array<Array<String>> = [];

		for (i in firstArray)
		{
			var parts:Array<String> = i.split('--');
			if (parts == null || parts.length < 2) parts = [i, ''];
			swagGoodArray.push(parts);
		}

		if (swagGoodArray.length == 0)
			swagGoodArray.push(['Friday', 'Night']);

		return swagGoodArray;
	}

	var transitioning:Bool = false;
	
	var newTitle:Bool = false;
	var titleTimer:Float = 0;

	override function update(elapsed:Float)
	{
		if (FlxG.sound.music != null)
			Conductor.songPosition = FlxG.sound.music.time;
		// 音乐为 null 的兜底在 MusicBeatState.update 里统一处理，避免重复推进
		// FlxG.watch.addQuick('amp', FlxG.sound.music.amplitude);

		var pressedEnter:Bool = FlxG.keys.justPressed.ENTER || controls.ACCEPT;

		var gamepad:FlxGamepad = FlxG.gamepads.lastActive;

		if (gamepad != null)
		{
			if (gamepad.justPressed.START)
				pressedEnter = true;

			#if switch
			if (gamepad.justPressed.B)
				pressedEnter = true;
			#end
		}
		
		if (newTitle) {
			titleTimer += CoolUtil.boundTo(elapsed, 0, 1);
			if (titleTimer > 2) titleTimer -= 2;
		}

		// for testing purposes
		/*
		if (FlxG.keys.checkStatus(FlxKey.SEVEN, JUST_PRESSED))
			throw 'Crash test';
		*/


		
		sarcasmKeysBuffer += KeyboardFunctions.keypressToString();
		if (sarcasmKeysBuffer.length >= 32)
			sarcasmKeysBuffer = sarcasmKeysBuffer.substring(1);

		for (wordRaw in sarcasmKeys)
		{
			final word:String = wordRaw.toUpperCase();
			if (sarcasmKeysBuffer.contains(word) && allowedShit.match(word))
			{
				switch (word)
				{
					case 'ANNOUNCER':
						FlxG.sound.play(Paths.sound('sarcasmComplete'));
						trace('Were you talking about Portal 2?');
						sarcasmKeysBuffer = '';

		                var randomVar:Int = 0;
						if (!ClientPrefs.wheatleySpace) randomVar = Std.random(15);
			            if (ClientPrefs.wheatleySpace) randomVar = 8;
		                trace(randomVar);
	                	if (randomVar == 8)
		                {
			                trace('Hello? Anyone in there? Hello?...');
							#if VIDEOS_ALLOWED
							startVideo('alone');
							wheatley = true; // I actually needed this for an check :P
							#else 
							throw 'Is anyone there?';
							#end
		                }
				}
			}
		}

		if (initialized && !transitioning && skippedIntro)
		{
			if (newTitle && !pressedEnter)
			{
				var timer:Float = titleTimer;
				if (timer >= 1)
					timer = (-timer) + 2;
				
				timer = FlxEase.quadInOut(timer);
				
				titleText.color = FlxColor.interpolate(titleTextColors[0], titleTextColors[1], timer);
				titleText.alpha = FlxMath.lerp(titleTextAlphas[0], titleTextAlphas[1], timer);
			}
			
			if(pressedEnter)
			{
				titleText.color = FlxColor.WHITE;
				titleText.alpha = 1;
				
				if(titleText != null) {
					try {
						titleText.animation.play('press');
					} catch (e:Dynamic) {}
				}

				FlxG.camera.flash(ClientPrefs.flashing ? FlxColor.WHITE : 0x4CFFFFFF, 1);
				FlxG.sound.play(Paths.sound('confirmMenu'), 0.7);

				transitioning = true;

				new FlxTimer().start(1, function(tmr:FlxTimer)
				{
					if (mustUpdate) {
						FlxG.switchState(OutdatedState.new);
					} else {
						FlxG.switchState(MainMenuState.new);
					}
					closedState = true;
				});
			}
		}

		if (initialized && pressedEnter && !skippedIntro)
		{
			skipIntro();
		}

		if(swagShader != null)
		{
			if(controls.UI_LEFT) swagShader.hue -= elapsed * 0.1;
			if(controls.UI_RIGHT) swagShader.hue += elapsed * 0.1;
		}

		super.update(elapsed);
	}

	function createCoolText(textArray:Array<String>, ?offset:Float = 0)
	{
		// credits 真的要出现时才铺黑底，平时保持标题页可见
		if (blackScreen != null) blackScreen.visible = true;

		for (i in 0...textArray.length)
		{
			var money:Alphabet = new Alphabet(0, 0, textArray[i], true);
			money.screenCenter(X);
			money.y += (i * 60) + 200 + offset;
			if(credGroup != null && textGroup != null) {
				credGroup.add(money);
				textGroup.add(money);
			}
		}
	}

	function addMoreText(text:String, ?offset:Float = 0)
	{
		if(textGroup != null && credGroup != null) {
			var coolText:Alphabet = new Alphabet(0, 0, text, true);
			coolText.screenCenter(X);
			coolText.y += (textGroup.length * 60) + 200 + offset;
			credGroup.add(coolText);
			textGroup.add(coolText);
		}
	}

	function deleteCoolText()
	{
		while (textGroup.members.length > 0)
		{
			credGroup.remove(textGroup.members[0], true);
			textGroup.remove(textGroup.members[0], true);
		}
	}

	private var sickBeats:Int = 0; //Basically curBeat but won't be skipped if you hold the tab or resize the screen
	public static var closedState:Bool = false;
	override function beatHit()
	{
		super.beatHit();

		FlxG.camera.zoom += 0.015;

		FlxTween.tween(FlxG.camera, {zoom: 1}, Conductor.crochet / 1200, {ease: FlxEase.quadOut});

		if(logoBl != null) {
			try {
				logoBl.animation.play('bump', true);
			} catch (e:Dynamic) {}
		}

		if(gfDance != null) {
			danceLeft = !danceLeft;
			try {
				if (danceLeft)
					gfDance.animation.play('danceRight');
				else
					gfDance.animation.play('danceLeft');
			} catch (e:Dynamic) {}
		}

		if(!closedState) {
			sickBeats++;
			switch (sickBeats)
			{
				case 1:
					FlxG.sound.playMusic(Paths.music('freakyMenu-' + ClientPrefs.daMenuMusic), 0);

					if (FlxG.sound.music != null) FlxG.sound.music.fadeIn(4, 0, 0.7);
				case 2:
					#if PSYCH_WATERMARKS
					createCoolText(['Psych Engine by'], 40);
					#else
					createCoolText(['ninjamuffin99', 'phantomArcade', 'kawaisprite', 'evilsk8er']);
					#end
				case 4:
					#if PSYCH_WATERMARKS
					addMoreText('Shadow Mario', 40);
					addMoreText('Riveren', 40);
					#else
					addMoreText('present');
					#end
				case 5:
					deleteCoolText();
				case 6:
					#if PSYCH_WATERMARKS
					createCoolText(['Not associated', 'with'], -40);
					#else
					createCoolText(['In association', 'with'], -40);
					#end
				case 8:
					addMoreText('newgrounds', -40);
					ngSpr.visible = true;
				case 9:
					deleteCoolText();
					ngSpr.visible = false;
				case 10:
					createCoolText([curWacky[0]]);
				case 12:
					addMoreText(curWacky[1]);
				case 13:
					deleteCoolText();
				case 14:
					addMoreText('Friday');
				case 15:
					addMoreText('Night');
				case 16:
					addMoreText('Funkin');

				case 17:
					skipIntro();
			}
		}
	}

	var skippedIntro:Bool = false;
	var increaseVolume:Bool = false;
	function skipIntro():Void
	{
		if (!skippedIntro)
		{
			// logoBumpin 图集缺失时 logoBl 会是 null，这里判空避免兜底路径再崩一次
			if (logoBl != null)
			{
				FlxTween.tween(logoBl, {y: titleJSON.endY}, 1.4, {ease: FlxEase.expoInOut});

				logoBl.angle = -4;

				new FlxTimer().start(0.01, function(tmr:FlxTimer)
				{
					if (logoBl.angle == -4)
						FlxTween.angle(logoBl, logoBl.angle, 4, 4, {ease: FlxEase.quartInOut});
					if (logoBl.angle == 4)
						FlxTween.angle(logoBl, logoBl.angle, -4, 4, {ease: FlxEase.quartInOut});
				}, 0);
			}

			remove(ngSpr);
			if (credGroup != null) remove(credGroup);
			FlxG.camera.flash(FlxColor.WHITE, 4);
			skippedIntro = true;
			if (titleText != null) { titleText.alpha = 1; titleText.color = FlxColor.WHITE; }
			BootLog.log('TitleState', 'skipIntro 完成，标题页可交互');
		}
	}
}

// copied & pasted from an haxelib, but it's better
private class KeyboardFunctions
{
    /**
     * Just a simple function to determine which key was pressed. Good for sequential keypresses. An example of how to use this is by simply adding the value to a string in the update function.
     * 
     * Ex: 
     * ```
     * public var value:String = '';
     * override function update(elapsed:Float) {
     *      value += keypressToString(); // This will add a key to the string everytime a key is pressed
     * }
     * ```
     * @return Key that was pressed as a String
     */
    public static function keypressToString():String
    {
        var characterToAdd:String = "";
        if (FlxG.keys.justPressed.ANY) {
            final key = cast(FlxG.keys.firstJustPressed(), FlxKey);
            if (key != FlxKey.NONE){
                final i = key.toString().toUpperCase();
                characterToAdd += FlxKey.fromStringMap.get(i);
            }
        }
        return characterToAdd;
    }
}