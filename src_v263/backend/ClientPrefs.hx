package backend;

import flixel.util.FlxSave;
import flixel.input.keyboard.FlxKey;
import flixel.input.gamepad.FlxGamepadInputID;

import states.TitleState;

// Add a variable here and it will get automatically saved
@:structInit class SaveVariables {
	public var downScroll:Bool = false;
	public var middleScroll:Bool = false;
	public var opponentStrums:Bool = true;
	public var showFPS:Bool = true;

	// ===== Optimization Pack =====
	public var disableGC:Bool = false;        // 关闭垃圾回收（H-Slice 移植）
	public var hideOverlapped:Float = 0.0;    // 重叠音符隐藏距离(px)，0 = 关闭
	public var lang:String = '中文';           // 仅 中文 / English
	public var cacheCharts:Bool = false;
	/** v319：多 K 模式（默认关）。开 = 按谱面 keyCount 建列、箭头按 4/n 缩放、材质强制 chip 无着色器、只读 json。
	 *  关 = 与之前版本完全一致（4 轨 / 原材质 / HCC 照旧可读）。 */
	public var multiK:Bool = false;
	/** v321：多 K 键位方案（值就是 MultiK.schemeNames() 里那一串，string 型选项存原值） */
	public var multiKScheme:String = 'Default (A S D F SPACE J K L ;)';
	public var cacheLabel:String = '';        // 优先使用的谱面缓存档案（空=auto/自动）
	public var noteLimit:Float = 0.0;          // 同屏物量上限（同时存在的音符数），0 = 关闭
	public var jumpRead:Bool = true;           // 跳读：密集段按「和弦组」抽样生成（需超级性能模式 + 整表缓存）
	public var jumpBudget:Float = 120.0;       // 跳读每帧预算（0 = 跟随同屏物量上限）
	public var spTeDraw:Bool = false;          // v261：TE 式绘制层跳过（实验，固定池 + 像素间距，仅超性 + 整表）
	public var chunkCache:Bool = false;          // 分块谱面缓存（v6）
	public var chunkCarry:Bool = true;           // 分块间携带长条尾段
	public var jumpSplit:Bool = true;            // v205：跳读配额分侧计算（开 = 每侧各自 budget；关 = 两侧合计 budget）
	public var spBetterSwallow:Bool = true;      // v273：更好的吞噬箭头（JSE 式：过了判定线还堵在队列里的箭头不再摆出来，直接记账命中；关 = 完全走原来那套）
	public var spBetterSwallowSp:Bool = true;    // v273：更好的吞噬箭头（仅超级性能模式）——超性下过线的视觉箭头直接丢，判定已由批量结算记过
	public var skipTrapNotes:Bool = false;      // v308：跳过我方陷阱箭头（按 noteType 名识别，清单见 trapNotes.txt）——不判、不计入物量；对手侧照打
	public var spHorizon:Bool = true;          // 可视地平线收紧：只生成屏幕上能看到的那一段（否则同屏上限大半浪费在屏幕外）
	public var spHorizonMs:Float = 0.0;        // 可视地平线时长(ms)，0 = 按屏幕高度与谱面速度自动算
	public var sortSpawnNotes:Bool = true;     // 生成前对未生成音符排序（默认开；物量极大时可关掉省开销）
	public var throttleSettle:Bool = true;     // 结算/HUD 节流（开=每 33ms 结算一次；关=每颗即刻结算，精度最高但最费）
	public var showNps:Bool = true;            // 显示并计算 NPS（关=不统计也不显示，省掉每帧桶运算与文本拼接）
	public var hudCountBatch:Float = 50000;    // 左侧 HUD 统计速度：每帧扫多少颗（5万 - 5亿）
	public var wrMode:Bool = false;            // WR 模式（默认关）：忽略假物量（Change Note Multiplier），物量只算真实颗数，申报纪录用
	public var superPerf:Bool = false;         // 超级性能模式：按时间轴批量结算，密集段只画假 Note（仅缓存谱面生效）
	public var artRateLimit:Bool = true;       // 判定艺术字限速（开=最多 60 次/秒；关=不限速，每帧都弹）
	public var comboWithOpponent:Bool = false;  // 连击含对手物量：开=自动播放时 combo 累计对手音符、对手侧只弹连击；关=原版口径
	public var diagClusters:Bool = false;        // 和弦完整性诊断：进谱时扫描缓存并写 diag_clusters.txt
	public var strumFx:Bool = true;             // 超级性能模式下箭头/按钮打击特效（开=双方箭头会亮；关=完全不动，最省）
	public var charAnim:Bool = true;             // 超级性能模式下角色唱歌动画（开=按命中 lane 节流播放 sing；关=完全不播，最省）
	public var stageFromJson:Bool = true;        // 有 hcc 缓存时是否仍从 json 读舞台数据/背景图（关=用默认舞台，省加载与内存）
	public var flashing:Bool = true;
	public var autoPause:Bool = true;
	public var antialiasing:Bool = true;
	public var noteSkin:String = 'Default';
	public var splashSkin:String = 'Psych';
	public var splashAlpha:Float = 0.6;
	public var splashFx:Bool = true;             // v199：普通模式喷溅特效总开关（关=自己/对手都不出）
	public var spSplashFx:Bool = true;           // v199：超级性能模式喷溅特效开关（双方都出，按 105 BPM）
	public var spBetterHoldSplash:Bool = true;   // v277：更好的长条特效（JSE 式长按持续喷溅，两档通用；关 = 回到只有箭头命中弹一次的老样子）
	public var noteNoShader:Bool = false;        // v236：无着色器渲染（箭头/打击特效/喷溅三层一起不走 RGB 染色 shader）
	public var sustainAlpha:Float = 0.6;         // v297：长条透明度（原 solidSustain 开关改百分比，默认 0.6 与原版一致）
	public var lowQuality:Bool = false;
	public var shaders:Bool = true;
	public var cacheOnGPU:Bool = #if !switch false #else true #end; //From Stilic
	public var framerate:Int = 60;
	public var camZooms:Bool = true;
	public var hideHud:Bool = false;
	/** 详细结果显示（左侧栏）：默认关闭；开启后左侧显示 Hits/Combo/判定明细/NPS 整列 */
	public var showDetailHud:Bool = false;
	public var showMemoryHud:Bool = false;
	/** v243：血条正上方的 NPS 统计面板（对手/我方/相加 三行），默认关闭 */
	public var showNpsPanel:Bool = false;
	/** v243：血条正上方第 4 行 Rendered/Skipped 统计，默认关闭 */
	public var showRenderStats:Bool = false;

	// ===== 渲染模式（v176 起可用：见 add/backend/RenderRecorder.hx）=====
	public var ffmpegMode:Bool = false;        // 渲染模式总开关（当前不产生任何效果）
	public var recordMode:Bool = false;        // v208：录制模式总开关（实时录制，打完问是否保存）
	public var recordAudio:Bool = true;        // v260：录制模式把 Inst/Voices 合成进视频
	/** v291：渲染模式在【成片写完之后】离线用 ffmpeg 合音轨。
	 *  渲染过程依旧全程静音（从不播音乐），这个开关只影响渲染结束后的后处理。 */
	public var renderAudio:Bool = false;
	public var targetFPS:Float = 60.0;         // 渲染的帧率：输出视频的帧率，与游戏最大帧率无关
	public var unlockFPS:Bool = false;         // 渲染时解除帧率上限（帧率越高渲染越快）
	public var renderBitrate:Float = 5.0;      // 视频码率（Mbps）
	public var vidEncoder:String = 'libx264';  // 视频编码器
	public var renderPath:String = 'assets/gameRenders/'; // 输出路径
	public var oldFFmpegMode:Bool = false;     // 经典渲染模式（逐帧截图，非管道）
	public var lossless:Bool = false;          // 经典模式：PNG 无损 / JPEG
	public var quality:Int = 50;               // 经典模式：JPEG 质量
	public var renderGCRate:Float = 5.0;       // 渲染时每 N 秒强制一次 GC，0 = 不 GC
	public var showRatingPopup:Bool = true;
	public var showComboText:Bool = true;
	public var showNotes:Bool = true;
	public var noteOffset:Int = 0;
	public var arrowRGB:Array<Array<FlxColor>> = [
		[0xFFC24B99, 0xFFFFFFFF, 0xFF3C1F56],
		[0xFF00FFFF, 0xFFFFFFFF, 0xFF1542B7],
		[0xFF12FA05, 0xFFFFFFFF, 0xFF0A4447],
		[0xFFF9393F, 0xFFFFFFFF, 0xFF651038]];
	public var arrowRGBPixel:Array<Array<FlxColor>> = [
		[0xFFE276FF, 0xFFFFF9FF, 0xFF60008D],
		[0xFF3DCAFF, 0xFFF4FFFF, 0xFF003060],
		[0xFF71E300, 0xFFF6FFE6, 0xFF003100],
		[0xFFFF884E, 0xFFFFFAF5, 0xFF6C0000]];

	public var ghostTapping:Bool = true;
	// ===== 手机版移植：触屏相关 =====
	public var invisibleHitbox:Bool = false;      // 隐形判定区
	public var invisibleButtonPause:Bool = false; // 隐形暂停键
	public var timeBarType:String = 'Time Left';
	public var scoreZoom:Bool = true;
	public var noReset:Bool = false;
	public var healthBarAlpha:Float = 1;
	public var hitsoundVolume:Float = 0;
	public var pauseMusic:String = 'Tea Time';
	public var checkForUpdates:Bool = true;
	public var comboStacking:Bool = true;
	public var gameplaySettings:Map<String, Dynamic> = [
		'scrollspeed' => 1.0,
		'scrolltype' => 'multiplicative', 
		// anyone reading this, amod is multiplicative speed mod, cmod is constant speed mod, and xmod is bpm based speed mod.
		// an amod example would be chartSpeed * multiplier
		// cmod would just be constantSpeed = chartSpeed
		// and xmod basically works by basing the speed on the bpm.
		// iirc (beatsPerSecond * (conductorToNoteDifference / 1000)) * noteSize (110 or something like that depending on it, prolly just use note.height)
		// bps is calculated by bpm / 60
		// oh yeah and you'd have to actually convert the difference to seconds which I already do, because this is based on beats and stuff. but it should work
		// just fine. but I wont implement it because I don't know how you handle sustains and other stuff like that.
		// oh yeah when you calculate the bps divide it by the songSpeed or rate because it wont scroll correctly when speeds exist.
		// -kade
		'songspeed' => 1.0,
		'healthgain' => 1.0,
		'healthloss' => 1.0,
		'instakill' => false,
		'practice' => false,
		'botplay' => false,
		'opponentplay' => false
	];

	public var comboOffset:Array<Int> = [0, 0, 0, 0];
	public var ratingOffset:Int = 0;
	public var perfectWindow:Int = 15;
	public var sickWindow:Int = 45;
	public var goodWindow:Int = 90;
	public var badWindow:Int = 135;
	public var safeFrames:Float = 10;
	public var guitarHeroSustains:Bool = true;
	public var discordRPC:Bool = true;
}

class ClientPrefs {
	public static var data:SaveVariables = {};
	public static var defaultData:SaveVariables = {};

	//Every key has two binds, add your key bind down here and then add your control on options/ControlsSubState.hx and Controls.hx
	public static var keyBinds:Map<String, Array<FlxKey>> = [
		//Key Bind, Name for ControlsSubState
		'note_up'		=> [W, UP],
		'note_left'		=> [A, LEFT],
		'note_down'		=> [S, DOWN],
		'note_right'	=> [D, RIGHT],
		
		'ui_up'			=> [W, UP],
		'ui_left'		=> [A, LEFT],
		'ui_down'		=> [S, DOWN],
		'ui_right'		=> [D, RIGHT],
		
		'accept'		=> [SPACE, ENTER],
		'back'			=> [BACKSPACE, ESCAPE],
		'pause'			=> [ENTER, ESCAPE],
		'reset'			=> [R],
		
		'volume_mute'	=> [ZERO],
		'volume_up'		=> [NUMPADPLUS, PLUS],
		'volume_down'	=> [NUMPADMINUS, MINUS],
		
		'debug_1'		=> [SEVEN],
		'debug_2'		=> [EIGHT]
	];
	public static var gamepadBinds:Map<String, Array<FlxGamepadInputID>> = [
		'note_up'		=> [DPAD_UP, Y],
		'note_left'		=> [DPAD_LEFT, X],
		'note_down'		=> [DPAD_DOWN, A],
		'note_right'	=> [DPAD_RIGHT, B],
		
		'ui_up'			=> [DPAD_UP, LEFT_STICK_DIGITAL_UP],
		'ui_left'		=> [DPAD_LEFT, LEFT_STICK_DIGITAL_LEFT],
		'ui_down'		=> [DPAD_DOWN, LEFT_STICK_DIGITAL_DOWN],
		'ui_right'		=> [DPAD_RIGHT, LEFT_STICK_DIGITAL_RIGHT],
		
		'accept'		=> [A, START],
		'back'			=> [B],
		'pause'			=> [START],
		'reset'			=> [BACK]
	];
	public static var defaultKeys:Map<String, Array<FlxKey>> = null;
	public static var defaultButtons:Map<String, Array<FlxGamepadInputID>> = null;

	public static function resetKeys(controller:Null<Bool> = null) //Null = both, False = Keyboard, True = Controller
	{
		if(controller != true)
			for (key in keyBinds.keys())
				if(defaultKeys.exists(key))
					keyBinds.set(key, defaultKeys.get(key).copy());

		if(controller != false)
			for (button in gamepadBinds.keys())
				if(defaultButtons.exists(button))
					gamepadBinds.set(button, defaultButtons.get(button).copy());
	}

	public static function clearInvalidKeys(key:String)
	{
		var keyBind:Array<FlxKey> = keyBinds.get(key);
		var gamepadBind:Array<FlxGamepadInputID> = gamepadBinds.get(key);
		while(keyBind != null && keyBind.contains(NONE)) keyBind.remove(NONE);
		while(gamepadBind != null && gamepadBind.contains(NONE)) gamepadBind.remove(NONE);
	}

	public static function loadDefaultKeys()
	{
		defaultKeys = keyBinds.copy();
		defaultButtons = gamepadBinds.copy();
	}

	public static function saveSettings() {
		for (key in Reflect.fields(data))
			Reflect.setField(FlxG.save.data, key, Reflect.field(data, key));

		#if ACHIEVEMENTS_ALLOWED Achievements.save(); #end
		FlxG.save.flush();

		//Placing this in a separate save so that it can be manually deleted without removing your Score and stuff
		var save:FlxSave = new FlxSave();
		save.bind('controls_v3', CoolUtil.getSavePath());
		save.data.keyboard = keyBinds;
		save.data.gamepad = gamepadBinds;
		save.flush();
		FlxG.log.add("Settings saved!");
	}

	public static function loadPrefs() {
		#if ACHIEVEMENTS_ALLOWED Achievements.load(); #end

		for (key in Reflect.fields(data))
			if (key != 'gameplaySettings' && Reflect.hasField(FlxG.save.data, key))
				Reflect.setField(data, key, Reflect.field(FlxG.save.data, key));
		
		if(Main.fpsVar != null)
			Main.fpsVar.visible = data.showFPS;

		#if (!html5 && !switch)
		FlxG.autoPause = ClientPrefs.data.autoPause;

		if(FlxG.save.data.framerate == null) {
			final refreshRate:Int = FlxG.stage.application.window.displayMode.refreshRate;
			data.framerate = Std.int(FlxMath.bound(refreshRate, 20, 1200));
		}
		#end

		if(data.framerate > FlxG.drawFramerate)
		{
			FlxG.updateFramerate = data.framerate;
			FlxG.drawFramerate = data.framerate;
		}
		else
		{
			FlxG.drawFramerate = data.framerate;
			FlxG.updateFramerate = data.framerate;
		}

		if(FlxG.save.data.gameplaySettings != null)
		{
			var savedMap:Map<String, Dynamic> = FlxG.save.data.gameplaySettings;
			for (name => value in savedMap)
				data.gameplaySettings.set(name, value);
		}
		
		// flixel automatically saves your volume!
		if(FlxG.save.data.volume != null)
			FlxG.sound.volume = FlxG.save.data.volume;
		if (FlxG.save.data.mute != null)
			FlxG.sound.muted = FlxG.save.data.mute;

		#if DISCORD_ALLOWED
		DiscordClient.check();
		#end

		// controls on a separate save file
		var save:FlxSave = new FlxSave();
		save.bind('controls_v3', CoolUtil.getSavePath());
		if(save != null)
		{
			if(save.data.keyboard != null)
			{
				var loadedControls:Map<String, Array<FlxKey>> = save.data.keyboard;
				for (control => keys in loadedControls)
					if(keyBinds.exists(control)) keyBinds.set(control, keys);
			}
			if(save.data.gamepad != null)
			{
				var loadedControls:Map<String, Array<FlxGamepadInputID>> = save.data.gamepad;
				for (control => keys in loadedControls)
					if(gamepadBinds.exists(control)) gamepadBinds.set(control, keys);
			}
			reloadVolumeKeys();
		}
	}

	inline public static function getGameplaySetting(name:String, defaultValue:Dynamic = null, ?customDefaultValue:Bool = false):Dynamic
	{
		if(!customDefaultValue) defaultValue = defaultData.gameplaySettings.get(name);
		return /*PlayState.isStoryMode ? defaultValue : */ (data.gameplaySettings.exists(name) ? data.gameplaySettings.get(name) : defaultValue);
	}

	public static function reloadVolumeKeys()
	{
		TitleState.muteKeys = keyBinds.get('volume_mute').copy();
		TitleState.volumeDownKeys = keyBinds.get('volume_down').copy();
		TitleState.volumeUpKeys = keyBinds.get('volume_up').copy();
		toggleVolumeKeys(true);
	}
	public static function toggleVolumeKeys(?turnOn:Bool = true)
	{
		FlxG.sound.muteKeys = turnOn ? TitleState.muteKeys : [];
		FlxG.sound.volumeDownKeys = turnOn ? TitleState.volumeDownKeys : [];
		FlxG.sound.volumeUpKeys = turnOn ? TitleState.volumeUpKeys : [];
	}
}
