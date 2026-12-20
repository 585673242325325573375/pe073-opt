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
	public var flashing:Bool = true;
	public var autoPause:Bool = true;
	public var antialiasing:Bool = true;
	public var noteSkin:String = 'Default';
	public var splashSkin:String = 'Psych';
	public var splashAlpha:Float = 0.6;
	public var lowQuality:Bool = false;
	public var shaders:Bool = true;
	public var cacheOnGPU:Bool = #if !switch false #else true #end; //From Stilic
	public var framerate:Int = 60;
	public var camZooms:Bool = true;
	public var hideHud:Bool = false;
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
	public var sickWindow:Int = 45;
	public var goodWindow:Int = 90;
	public var badWindow:Int = 135;
	public var safeFrames:Float = 10;
	public var guitarHeroSustains:Bool = true;
	public var discordRPC:Bool = true;
	public var noMarvJudge:Bool = true; // 临时 true：0.7.3 PlayState 按 ratingsData[0..3] 索引取 sick/good/bad/shit、HUD 也只有 4 张图；第 5 批换 PlayState+HUD 后改 false 启用 perfect 五档
	public var globalAntialiasing:Bool = true;
	public var cursing:Bool = true;
	public var daMenuMusic:String = 'Default';
	public var spaceVPose:Bool = true; // 1.47：空格键 V-Pose 嘲讽
	public var tauntOnGo:Bool = true; // 1.47：GO 时嘲讽
	public var JSEngineRecharts:Bool = false; // 1.47：JSE 重制谱面模式
	public var alwaysTriggerCutscene:Bool = false; // 1.47：自由选曲也触发过场
	public var iconBounceType:String = 'New Psych'; // 1.47：血条图标弹跳风格
	public var rainbowFPS:Bool = false; // 1.47：彩虹 FPS 计数
	public var ffmpegMode:Bool = false; // 1.47：实时录制模式（第 6 批接 PlayState 后生效）
	public var targetFPS:Int = 60; // 1.47：录制目标帧率
	public var showRamUsage:Bool = true; // 1.47：显示内存
	public var showMaxRamUsage:Bool = false; // 1.47：显示内存峰值
	public var debugInfo:Bool = false; // 1.47：显示当前 state 调试信息
	public var resolution:String = '1280x720'; // 1.47：窗口分辨率
	public var dynamicSpawnTime:Bool = true; // 1.47：音符生成时间跟随滚动速度
	public var noteSpawnTime:Float = 1; // 1.47：音符提前出现倍数
	public var controllerMode:Bool = false;
	public var ratingCounter:Bool = false; // 1.47：结算/制作人名单显示音符总数
	public var oppNoteAlpha:Float = 0.65; // 1.47：对手轨道透明度
	public var rainbowTime:Float = 5.0; // 1.47：Rainbow 彩色周期（秒）
	public var wheatleySpace:Bool = true; // 1.47：标题界面空格彩蛋
	public var autosaveCharts:Bool = true; // 1.47：谱面编辑器自动保存
	public var antiCheatEnable:Bool = false; // 1.47
	public var bfIconStyle:String = 'Default'; // 1.47
	public var botLightStrum:Bool = true; // 1.47
	public var botTxtFade:Bool = true; // 1.47
	public var botTxtStyle:String = 'Vanilla'; // 1.47
	public var botWatermark:Bool = true; // 1.47
	public var cameraPanning:Bool = true; // 1.47
	public var charsAndBG:Bool = true; // 1.47
	public var colorRatingHit:Bool = true; // 1.47
	public var comboPopups:Bool = true; // 1.47
	public var complexAccuracy:Bool = false; // 1.47
	public var enableGC:Bool = true; // 1.47
	public var ezSpam:Bool = false; // 1.47
	public var ffmpegInfo:String = 'None'; // 1.47
	public var ghostTapAnim:Bool = true; // 1.47
	public var healthBarStyle:String = 'Vanilla'; // 1.47
	public var hitsoundType:String = 'osu!mania'; // 1.47
	public var iconBopWhen:String = 'Every Beat'; // 1.47
	public var instaRestart:Bool = false; // 1.47
	public var laneUnderlay:Bool = false; // 1.47
	public var laneUnderlayAlpha:Float = 1; // 1.47
	public var lengthIntro:Bool = true; // 1.47
	public var lessBotLag:Bool = false; // 1.47
	public var missRating:Bool = false; // 1.47
	public var missSoundShit:Bool = false; // 1.47
	public var noBopLimit:Bool = false; // 1.47
	public var noGunsRNG:Bool = false; // 1.47
	public var noHitFuncs:Bool = false; // 1.47
	public var noRenderGC:Bool = false; // 1.47
	public var noSkipFuncs:Bool = false; // 1.47
	public var noSpawnFunc:Bool = false; // 1.47
	public var ogHPColor:Bool = false; // 1.47
	public var oldFFmpegMode:Bool = false; // 1.47
	public var oldSusStyle:Bool = false; // 1.47
	public var oppNoteSplashes:Bool = true; // 1.47
	public var opponentLightStrum:Bool = true; // 1.47
	public var opponentRateCount:Bool = true; // 1.47
	public var panIntensity:Float = 1; // 1.47
	public var pbRControls:Bool = false; // 1.47
	public var playerLightStrum:Bool = true; // 1.47
	public var randomBotplayText:Bool = true; // 1.47
	public var ratingIntensity:String = 'Normal'; // 1.47
	public var ratingPopups:Bool = true; // 1.47
	public var renderBitrate:Float = 5.0; // 1.47
	public var renderGCRate:Float = 5.0; // 1.47
	public var scoreStyle:String = 'Psych Engine'; // 1.47
	public var scoreTxtSize:Int = 0; // 1.47
	public var shitGivesMiss:Bool = false; // 1.47
	public var showComboInfo:Bool = true; // 1.47
	public var showMS:Bool = false; // 1.47
	public var showNPS:Bool = true; // 1.47
	public var showRendered:Bool = false; // 1.47
	public var showcaseMode:Bool = false; // 1.47
	public var showcaseST:String = 'JS'; // 1.47
	public var simplePopups:Bool = false; // 1.47
	public var smoothHPBug:Bool = false; // 1.47
	public var smoothHealth:Bool = true; // 1.47
	public var timeBarStyle:String = 'Vanilla'; // 1.47
	public var timeBounce:Bool = true; // 1.47
	public var trollMaxSpeed:String = 'Medium'; // 1.47
	public var unlockFPS:Bool = false; // 1.47
	public var vidEncoder:String = 'libx264'; // 1.47
	public var voiidTrollMode:Bool = false; // 1.47
	public var watermarkStyle:String = 'Vanilla'; // 1.47
	public var ytWatermarkPosition:String = 'Hidden'; // 1.47
	public var rateNameStuff:String = 'Quotes'; // 1.47：Visuals & UI 用
	public var splashType:String = 'Default'; // 1.47：Visuals & UI 用 // 1.47：用手柄游玩（GameplaySettings 的 Controller Mode）
	public var disableSplash:Bool = false; // 1.47：跳过开场启动动画
	public var disableAprilFools:Bool = false; // 1.47：关闭愚人节彩蛋
	public var peOGCrash:Bool = false; // 1.47：旧版崩溃处理
	public var lossless:Bool = false; // 1.47：无损截图
	public var quality:Float = 1.0; // 1.47：截图质量
	public var enableColorShader:Bool = false; // 1.47：启用音符颜色着色器
	public var noteColorStyle:String = 'Default'; // 1.47：音符颜色风格
	public var showNotes:Bool = true; // 1.47：显示音符
	public var noteSplashes:Bool = true; // 1.47：显示音符水花
	public var maxSplashLimit:Int = 64; // 1.47：同屏水花上限
	public var fastNoteSpawn:Bool = false; // 1.47：快速音符生成
	public var strumLitStyle:String = 'Default'; // 1.47：按键命中发光风格
	public var ratingType:String = 'Psych'; // 1.47：判定算法类型

}

class ClientPrefs {
	//Quants（1.47 Note 的 Quant-Based 配色表）
	public static var quantRGB:Array<Array<FlxColor>> = [
		[0xFFF9393F, 0xFFFFFFFF, 0xFF651038], [0xFF3A48F5, 0xFFFFFFFF, 0xFF0C3D60],
		[0xFFB200FF, 0xFFFFFFFF, 0xFF57007F], [0xFFFFD800, 0xFFFFFFFF, 0xFF4D4100],
		[0xFFFF00DC, 0xFFFFFFFF, 0xFF740066], [0xFFFF6A00, 0xFFFFFFFF, 0xFF652800],
		[0xFF00FFFF, 0xFFFFFFFF, 0xFF004B5E], [0xFF12FA05, 0xFFFFFFFF, 0xFF0A4447],
		[0xFFFF7F7F, 0xFFFFFFFF, 0xFF592C2C], [0xFFD67FFF, 0xFFFFFFFF, 0xFF5F3870],
		[0xFF00FF90, 0xFFFFFFFF, 0xFF003921], [0xFF7F3300, 0xFFFFFFFF, 0xFF401800],
		[0xFF007F0E, 0xFFFFFFFF, 0xFF003404], [0xFF230093, 0xFFFFFFFF, 0xFF0F0043],
		[0xFFE7E7E7, 0xFFFFFFFF, 0xFF2A2A2A], [0xFF00AB64, 0xFFFFFFFF, 0xFF00321E],
		[0xFF000000, 0xFFFFFFFF, 0xFF000000], [0xFFA69C52, 0xFFFFFFFF, 0xFF2F2D17],
		[0xFFFFF9AB, 0xFFFFFFFF, 0xFF45442F], [0xFFFF6A00, 0xFFFFFFFF, 0xFF652800]];
	public static var defaultQuantRGB:Array<Array<FlxColor>> = [];


	// ===== 拆功能适配：1.47 静态访问兼容层 =====
	// 1.47 的代码写的是 ClientPrefs.xxx（静态），0.7.3 的存档在 data.xxx。
	// 这里给常用项做静态转发，两边同源，不需要改 1.47 原文。
	public static var showFPS(get, set):Bool;
	static function get_showFPS():Bool return data.showFPS;
	static function set_showFPS(v:Bool):Bool return data.showFPS = v;

	public static var globalAntialiasing(get, set):Bool;
	static function get_globalAntialiasing():Bool return data.globalAntialiasing;
	static function set_globalAntialiasing(v:Bool):Bool return data.globalAntialiasing = v;

	public static var framerate(get, set):Int;
	static function get_framerate():Int return data.framerate;
	static function set_framerate(v:Int):Int return data.framerate = v;

	public static var flashing(get, set):Bool;
	static function get_flashing():Bool return data.flashing;
	static function set_flashing(v:Bool):Bool return data.flashing = v;

	public static var iconBounceType(get, set):String;
	static function get_iconBounceType():String return data.iconBounceType;
	static function set_iconBounceType(v:String):String return data.iconBounceType = v;

	public static var rainbowFPS(get, set):Bool;
	static function get_rainbowFPS():Bool return data.rainbowFPS;
	static function set_rainbowFPS(v:Bool):Bool return data.rainbowFPS = v;

	public static var ffmpegMode(get, set):Bool;
	static function get_ffmpegMode():Bool return data.ffmpegMode;
	static function set_ffmpegMode(v:Bool):Bool return data.ffmpegMode = v;

	public static var targetFPS(get, set):Int;
	static function get_targetFPS():Int return data.targetFPS;
	static function set_targetFPS(v:Int):Int return data.targetFPS = v;

	public static var showRamUsage(get, set):Bool;
	static function get_showRamUsage():Bool return data.showRamUsage;
	static function set_showRamUsage(v:Bool):Bool return data.showRamUsage = v;

	public static var showMaxRamUsage(get, set):Bool;
	static function get_showMaxRamUsage():Bool return data.showMaxRamUsage;
	static function set_showMaxRamUsage(v:Bool):Bool return data.showMaxRamUsage = v;

	public static var debugInfo(get, set):Bool;
	static function get_debugInfo():Bool return data.debugInfo;
	static function set_debugInfo(v:Bool):Bool return data.debugInfo = v;


	public static var resolution(get, set):String;
	static function get_resolution():String return data.resolution;
	static function set_resolution(v:String):String return data.resolution = v;

	public static var dynamicSpawnTime(get, set):Bool;
	static function get_dynamicSpawnTime():Bool return data.dynamicSpawnTime;
	static function set_dynamicSpawnTime(v:Bool):Bool return data.dynamicSpawnTime = v;

	public static var noteSpawnTime(get, set):Float;
	static function get_noteSpawnTime():Float return data.noteSpawnTime;
	static function set_noteSpawnTime(v:Float):Float return data.noteSpawnTime = v;


	public static var disableSplash(get, set):Bool;
	static function get_disableSplash():Bool return data.disableSplash;
	static function set_disableSplash(v:Bool):Bool return data.disableSplash = v;

	public static var disableAprilFools(get, set):Bool;
	static function get_disableAprilFools():Bool return data.disableAprilFools;
	static function set_disableAprilFools(v:Bool):Bool return data.disableAprilFools = v;

	public static var peOGCrash(get, set):Bool;
	static function get_peOGCrash():Bool return data.peOGCrash;
	static function set_peOGCrash(v:Bool):Bool return data.peOGCrash = v;

	public static var lossless(get, set):Bool;
	static function get_lossless():Bool return data.lossless;
	static function set_lossless(v:Bool):Bool return data.lossless = v;

	public static var quality(get, set):Float;
	static function get_quality():Float return data.quality;
	static function set_quality(v:Float):Float return data.quality = v;

	public static var enableColorShader(get, set):Bool;
	static function get_enableColorShader():Bool return data.enableColorShader;
	static function set_enableColorShader(v:Bool):Bool return data.enableColorShader = v;

	public static var noteColorStyle(get, set):String;
	static function get_noteColorStyle():String return data.noteColorStyle;
	static function set_noteColorStyle(v:String):String return data.noteColorStyle = v;

	public static var showNotes(get, set):Bool;
	static function get_showNotes():Bool return data.showNotes;
	static function set_showNotes(v:Bool):Bool return data.showNotes = v;

	public static var noteSplashes(get, set):Bool;
	static function get_noteSplashes():Bool return data.noteSplashes;
	static function set_noteSplashes(v:Bool):Bool return data.noteSplashes = v;

	public static var maxSplashLimit(get, set):Int;
	static function get_maxSplashLimit():Int return data.maxSplashLimit;
	static function set_maxSplashLimit(v:Int):Int return data.maxSplashLimit = v;

	public static var fastNoteSpawn(get, set):Bool;
	static function get_fastNoteSpawn():Bool return data.fastNoteSpawn;
	static function set_fastNoteSpawn(v:Bool):Bool return data.fastNoteSpawn = v;

	public static var strumLitStyle(get, set):String;
	static function get_strumLitStyle():String return data.strumLitStyle;
	static function set_strumLitStyle(v:String):String return data.strumLitStyle = v;

	public static var ratingType(get, set):String;
	static function get_ratingType():String return data.ratingType;
	static function set_ratingType(v:String):String return data.ratingType = v;

	public static var splashType(get, set):String;
	static function get_splashType():String return data.splashType;
	static function set_splashType(v:String):String return data.splashType = v;

	public static var rateNameStuff(get, set):String;
	static function get_rateNameStuff():String return data.rateNameStuff;
	static function set_rateNameStuff(v:String):String return data.rateNameStuff = v;

	public static var oppNoteAlpha(get, set):Float;
	static function get_oppNoteAlpha():Float return data.oppNoteAlpha;
	static function set_oppNoteAlpha(v:Float):Float return data.oppNoteAlpha = v;

	public static var autosaveCharts(get, set):Bool;
	static function get_autosaveCharts():Bool return data.autosaveCharts;
	static function set_autosaveCharts(v:Bool):Bool return data.autosaveCharts = v;

	public static var wheatleySpace(get, set):Bool;
	static function get_wheatleySpace():Bool return data.wheatleySpace;
	static function set_wheatleySpace(v:Bool):Bool return data.wheatleySpace = v;

	public static var rainbowTime(get, set):Float;
	static function get_rainbowTime():Float return data.rainbowTime;
	static function set_rainbowTime(v:Float):Float return data.rainbowTime = v;

	public static var antiCheatEnable(get, set):Bool;
	static function get_antiCheatEnable():Bool return data.antiCheatEnable;
	static function set_antiCheatEnable(v:Bool):Bool return data.antiCheatEnable = v;

	public static var bfIconStyle(get, set):String;
	static function get_bfIconStyle():String return data.bfIconStyle;
	static function set_bfIconStyle(v:String):String return data.bfIconStyle = v;

	public static var botLightStrum(get, set):Bool;
	static function get_botLightStrum():Bool return data.botLightStrum;
	static function set_botLightStrum(v:Bool):Bool return data.botLightStrum = v;

	public static var botTxtFade(get, set):Bool;
	static function get_botTxtFade():Bool return data.botTxtFade;
	static function set_botTxtFade(v:Bool):Bool return data.botTxtFade = v;

	public static var botTxtStyle(get, set):String;
	static function get_botTxtStyle():String return data.botTxtStyle;
	static function set_botTxtStyle(v:String):String return data.botTxtStyle = v;

	public static var botWatermark(get, set):Bool;
	static function get_botWatermark():Bool return data.botWatermark;
	static function set_botWatermark(v:Bool):Bool return data.botWatermark = v;

	public static var cameraPanning(get, set):Bool;
	static function get_cameraPanning():Bool return data.cameraPanning;
	static function set_cameraPanning(v:Bool):Bool return data.cameraPanning = v;

	public static var charsAndBG(get, set):Bool;
	static function get_charsAndBG():Bool return data.charsAndBG;
	static function set_charsAndBG(v:Bool):Bool return data.charsAndBG = v;

	public static var colorRatingHit(get, set):Bool;
	static function get_colorRatingHit():Bool return data.colorRatingHit;
	static function set_colorRatingHit(v:Bool):Bool return data.colorRatingHit = v;

	public static var comboPopups(get, set):Bool;
	static function get_comboPopups():Bool return data.comboPopups;
	static function set_comboPopups(v:Bool):Bool return data.comboPopups = v;

	public static var complexAccuracy(get, set):Bool;
	static function get_complexAccuracy():Bool return data.complexAccuracy;
	static function set_complexAccuracy(v:Bool):Bool return data.complexAccuracy = v;

	public static var enableGC(get, set):Bool;
	static function get_enableGC():Bool return data.enableGC;
	static function set_enableGC(v:Bool):Bool return data.enableGC = v;

	public static var ezSpam(get, set):Bool;
	static function get_ezSpam():Bool return data.ezSpam;
	static function set_ezSpam(v:Bool):Bool return data.ezSpam = v;

	public static var ffmpegInfo(get, set):String;
	static function get_ffmpegInfo():String return data.ffmpegInfo;
	static function set_ffmpegInfo(v:String):String return data.ffmpegInfo = v;

	public static var ghostTapAnim(get, set):Bool;
	static function get_ghostTapAnim():Bool return data.ghostTapAnim;
	static function set_ghostTapAnim(v:Bool):Bool return data.ghostTapAnim = v;

	public static var healthBarStyle(get, set):String;
	static function get_healthBarStyle():String return data.healthBarStyle;
	static function set_healthBarStyle(v:String):String return data.healthBarStyle = v;

	public static var hitsoundType(get, set):String;
	static function get_hitsoundType():String return data.hitsoundType;
	static function set_hitsoundType(v:String):String return data.hitsoundType = v;

	public static var iconBopWhen(get, set):String;
	static function get_iconBopWhen():String return data.iconBopWhen;
	static function set_iconBopWhen(v:String):String return data.iconBopWhen = v;

	public static var instaRestart(get, set):Bool;
	static function get_instaRestart():Bool return data.instaRestart;
	static function set_instaRestart(v:Bool):Bool return data.instaRestart = v;

	public static var laneUnderlay(get, set):Bool;
	static function get_laneUnderlay():Bool return data.laneUnderlay;
	static function set_laneUnderlay(v:Bool):Bool return data.laneUnderlay = v;

	public static var laneUnderlayAlpha(get, set):Float;
	static function get_laneUnderlayAlpha():Float return data.laneUnderlayAlpha;
	static function set_laneUnderlayAlpha(v:Float):Float return data.laneUnderlayAlpha = v;

	public static var lengthIntro(get, set):Bool;
	static function get_lengthIntro():Bool return data.lengthIntro;
	static function set_lengthIntro(v:Bool):Bool return data.lengthIntro = v;

	public static var lessBotLag(get, set):Bool;
	static function get_lessBotLag():Bool return data.lessBotLag;
	static function set_lessBotLag(v:Bool):Bool return data.lessBotLag = v;

	public static var missRating(get, set):Bool;
	static function get_missRating():Bool return data.missRating;
	static function set_missRating(v:Bool):Bool return data.missRating = v;

	public static var missSoundShit(get, set):Bool;
	static function get_missSoundShit():Bool return data.missSoundShit;
	static function set_missSoundShit(v:Bool):Bool return data.missSoundShit = v;

	public static var noBopLimit(get, set):Bool;
	static function get_noBopLimit():Bool return data.noBopLimit;
	static function set_noBopLimit(v:Bool):Bool return data.noBopLimit = v;

	public static var noGunsRNG(get, set):Bool;
	static function get_noGunsRNG():Bool return data.noGunsRNG;
	static function set_noGunsRNG(v:Bool):Bool return data.noGunsRNG = v;

	public static var noHitFuncs(get, set):Bool;
	static function get_noHitFuncs():Bool return data.noHitFuncs;
	static function set_noHitFuncs(v:Bool):Bool return data.noHitFuncs = v;

	public static var noRenderGC(get, set):Bool;
	static function get_noRenderGC():Bool return data.noRenderGC;
	static function set_noRenderGC(v:Bool):Bool return data.noRenderGC = v;

	public static var noSkipFuncs(get, set):Bool;
	static function get_noSkipFuncs():Bool return data.noSkipFuncs;
	static function set_noSkipFuncs(v:Bool):Bool return data.noSkipFuncs = v;

	public static var noSpawnFunc(get, set):Bool;
	static function get_noSpawnFunc():Bool return data.noSpawnFunc;
	static function set_noSpawnFunc(v:Bool):Bool return data.noSpawnFunc = v;

	public static var ogHPColor(get, set):Bool;
	static function get_ogHPColor():Bool return data.ogHPColor;
	static function set_ogHPColor(v:Bool):Bool return data.ogHPColor = v;

	public static var oldFFmpegMode(get, set):Bool;
	static function get_oldFFmpegMode():Bool return data.oldFFmpegMode;
	static function set_oldFFmpegMode(v:Bool):Bool return data.oldFFmpegMode = v;

	public static var oldSusStyle(get, set):Bool;
	static function get_oldSusStyle():Bool return data.oldSusStyle;
	static function set_oldSusStyle(v:Bool):Bool return data.oldSusStyle = v;

	public static var oppNoteSplashes(get, set):Bool;
	static function get_oppNoteSplashes():Bool return data.oppNoteSplashes;
	static function set_oppNoteSplashes(v:Bool):Bool return data.oppNoteSplashes = v;

	public static var opponentLightStrum(get, set):Bool;
	static function get_opponentLightStrum():Bool return data.opponentLightStrum;
	static function set_opponentLightStrum(v:Bool):Bool return data.opponentLightStrum = v;

	public static var opponentRateCount(get, set):Bool;
	static function get_opponentRateCount():Bool return data.opponentRateCount;
	static function set_opponentRateCount(v:Bool):Bool return data.opponentRateCount = v;

	public static var panIntensity(get, set):Float;
	static function get_panIntensity():Float return data.panIntensity;
	static function set_panIntensity(v:Float):Float return data.panIntensity = v;

	public static var pbRControls(get, set):Bool;
	static function get_pbRControls():Bool return data.pbRControls;
	static function set_pbRControls(v:Bool):Bool return data.pbRControls = v;

	public static var playerLightStrum(get, set):Bool;
	static function get_playerLightStrum():Bool return data.playerLightStrum;
	static function set_playerLightStrum(v:Bool):Bool return data.playerLightStrum = v;

	public static var randomBotplayText(get, set):Bool;
	static function get_randomBotplayText():Bool return data.randomBotplayText;
	static function set_randomBotplayText(v:Bool):Bool return data.randomBotplayText = v;

	public static var ratingIntensity(get, set):String;
	static function get_ratingIntensity():String return data.ratingIntensity;
	static function set_ratingIntensity(v:String):String return data.ratingIntensity = v;

	public static var ratingPopups(get, set):Bool;
	static function get_ratingPopups():Bool return data.ratingPopups;
	static function set_ratingPopups(v:Bool):Bool return data.ratingPopups = v;

	public static var renderBitrate(get, set):Float;
	static function get_renderBitrate():Float return data.renderBitrate;
	static function set_renderBitrate(v:Float):Float return data.renderBitrate = v;

	public static var renderGCRate(get, set):Float;
	static function get_renderGCRate():Float return data.renderGCRate;
	static function set_renderGCRate(v:Float):Float return data.renderGCRate = v;

	public static var scoreStyle(get, set):String;
	static function get_scoreStyle():String return data.scoreStyle;
	static function set_scoreStyle(v:String):String return data.scoreStyle = v;

	public static var scoreTxtSize(get, set):Int;
	static function get_scoreTxtSize():Int return data.scoreTxtSize;
	static function set_scoreTxtSize(v:Int):Int return data.scoreTxtSize = v;

	public static var shitGivesMiss(get, set):Bool;
	static function get_shitGivesMiss():Bool return data.shitGivesMiss;
	static function set_shitGivesMiss(v:Bool):Bool return data.shitGivesMiss = v;

	public static var showComboInfo(get, set):Bool;
	static function get_showComboInfo():Bool return data.showComboInfo;
	static function set_showComboInfo(v:Bool):Bool return data.showComboInfo = v;

	public static var showMS(get, set):Bool;
	static function get_showMS():Bool return data.showMS;
	static function set_showMS(v:Bool):Bool return data.showMS = v;

	public static var showNPS(get, set):Bool;
	static function get_showNPS():Bool return data.showNPS;
	static function set_showNPS(v:Bool):Bool return data.showNPS = v;

	public static var showRendered(get, set):Bool;
	static function get_showRendered():Bool return data.showRendered;
	static function set_showRendered(v:Bool):Bool return data.showRendered = v;

	public static var showcaseMode(get, set):Bool;
	static function get_showcaseMode():Bool return data.showcaseMode;
	static function set_showcaseMode(v:Bool):Bool return data.showcaseMode = v;

	public static var showcaseST(get, set):String;
	static function get_showcaseST():String return data.showcaseST;
	static function set_showcaseST(v:String):String return data.showcaseST = v;

	public static var simplePopups(get, set):Bool;
	static function get_simplePopups():Bool return data.simplePopups;
	static function set_simplePopups(v:Bool):Bool return data.simplePopups = v;

	public static var smoothHPBug(get, set):Bool;
	static function get_smoothHPBug():Bool return data.smoothHPBug;
	static function set_smoothHPBug(v:Bool):Bool return data.smoothHPBug = v;

	public static var smoothHealth(get, set):Bool;
	static function get_smoothHealth():Bool return data.smoothHealth;
	static function set_smoothHealth(v:Bool):Bool return data.smoothHealth = v;

	public static var timeBarStyle(get, set):String;
	static function get_timeBarStyle():String return data.timeBarStyle;
	static function set_timeBarStyle(v:String):String return data.timeBarStyle = v;

	public static var timeBounce(get, set):Bool;
	static function get_timeBounce():Bool return data.timeBounce;
	static function set_timeBounce(v:Bool):Bool return data.timeBounce = v;

	public static var trollMaxSpeed(get, set):String;
	static function get_trollMaxSpeed():String return data.trollMaxSpeed;
	static function set_trollMaxSpeed(v:String):String return data.trollMaxSpeed = v;

	public static var unlockFPS(get, set):Bool;
	static function get_unlockFPS():Bool return data.unlockFPS;
	static function set_unlockFPS(v:Bool):Bool return data.unlockFPS = v;

	public static var vidEncoder(get, set):String;
	static function get_vidEncoder():String return data.vidEncoder;
	static function set_vidEncoder(v:String):String return data.vidEncoder = v;

	public static var voiidTrollMode(get, set):Bool;
	static function get_voiidTrollMode():Bool return data.voiidTrollMode;
	static function set_voiidTrollMode(v:Bool):Bool return data.voiidTrollMode = v;

	public static var watermarkStyle(get, set):String;
	static function get_watermarkStyle():String return data.watermarkStyle;
	static function set_watermarkStyle(v:String):String return data.watermarkStyle = v;

	public static var ytWatermarkPosition(get, set):String;
	static function get_ytWatermarkPosition():String return data.ytWatermarkPosition;
	static function set_ytWatermarkPosition(v:String):String return data.ytWatermarkPosition = v;

	public static var ratingCounter(get, set):Bool;
	static function get_ratingCounter():Bool return data.ratingCounter;
	static function set_ratingCounter(v:Bool):Bool return data.ratingCounter = v;

	public static var controllerMode(get, set):Bool;
	static function get_controllerMode():Bool return data.controllerMode;
	static function set_controllerMode(v:Bool):Bool return data.controllerMode = v;

	/** 1.47：复制按键数组（MainMenuState 改键用） */
	public static function copyKey(arrayToCopy:Array<FlxKey>):Array<FlxKey>
	{
		var copiedArray:Array<FlxKey> = arrayToCopy.copy();
		var i:Int = 0;
		while (i < copiedArray.length) {
			if (copiedArray[i] == null) copiedArray.remove(null);
			i++;
		}
		while (copiedArray.length < 2) copiedArray.push(null);
		return copiedArray;
	}

	/** 1.47：主菜单底部提示条开关 */
	public static var tipTexts:Bool = true;

	public static var data:SaveVariables = {};
	public static var defaultData:SaveVariables = {};

	//Every key has two binds, add your key bind down here and then add your control on options/ControlsSubState.hx and Controls.hx
	public static var keyBinds:Map<String, Array<FlxKey>> = [
		//Key Bind, Name for ControlsSubState
		'note_up'		=> [W, UP],
		'note_left'		=> [A, LEFT],
		'note_down'		=> [S, DOWN],
		'note_right'	=> [D, RIGHT],
		'bot_energy'	=> [CONTROL, NONE],
		'qt_taunt'		=> [SPACE, NONE],
		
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
		'bot_energy'	=> [RIGHT_SHOULDER, NONE],
		'qt_taunt'		=> [LEFT_SHOULDER, NONE],
		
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


	public static function loadDefaultStuff() {
		// 1.47 还会备份 defaultArrowRGB/defaultPixelRGB/defaultQuantRGB（颜色系统，随 PlayState 批接入）
		defaultKeys = keyBinds.copy();
	}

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

		if (Controls.instance != null) Controls.instance.reloadKeys(); // 适配层：改键后重建 action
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

		if (Controls.instance != null) Controls.instance.reloadKeys(); // 适配层：改键后重建 action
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
			data.framerate = Std.int(FlxMath.bound(refreshRate, 60, 240));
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

			if (Controls.instance != null) Controls.instance.reloadKeys(); // 适配层：读档后重建 action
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
