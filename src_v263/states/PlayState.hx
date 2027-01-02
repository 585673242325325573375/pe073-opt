package states;

import backend.Lang;

import backend.Highscore;
import backend.StageData;
import backend.WeekData;
import backend.Song;
import backend.Section;
import backend.Rating;
import backend.MemoryUtil;
import backend.ChartCache;
import backend.NoteMultiplier;
import backend.RenderRecorder;
import backend.LiveRecorder;
import debug.FPSCounter;
import substates.CacheNamingSubstate;
import substates.PauseSubState;

import flixel.FlxBasic;
import flixel.FlxObject;
import flixel.FlxSubState;
import flixel.addons.transition.FlxTransitionableState;
import flixel.util.FlxSort;
import flixel.util.FlxStringUtil;
import flixel.util.FlxSave;
import flixel.input.keyboard.FlxKey;
import flixel.animation.FlxAnimationController;
import lime.utils.Assets;
import openfl.utils.Assets as OpenFlAssets;
import openfl.events.KeyboardEvent;
import haxe.Json;

import cutscenes.CutsceneHandler;
import cutscenes.DialogueBoxPsych;

import states.StoryMenuState;
import states.FreeplayState;
import states.editors.ChartingState;
import states.editors.CharacterEditorState;

import substates.PauseSubState;
import substates.GameOverSubstate;

#if !flash
import flixel.addons.display.FlxRuntimeShader;
import openfl.filters.ShaderFilter;
#end

#if VIDEOS_ALLOWED
#if (hxCodec >= "3.0.0") import hxcodec.flixel.FlxVideo as VideoHandler;
#elseif (hxCodec >= "2.6.1") import hxcodec.VideoHandler as VideoHandler;
#elseif (hxCodec == "2.6.0") import VideoHandler;
#else import vlc.MP4Handler as VideoHandler; #end
#end

import objects.Note.EventNote;
import objects.*;
import states.stages.objects.*;

#if LUA_ALLOWED
import psychlua.*;
#else
import psychlua.LuaUtils;
import psychlua.HScript;
#end

#if SScript
import tea.SScript;
#end

/**
 * This is where all the Gameplay stuff happens and is managed
 *
 * here's some useful tips if you are making a mod in source:
 *
 * If you want to add your stage to the game, copy states/stages/Template.hx,
 * and put your stage code there, then, on PlayState, search for
 * "switch (curStage)", and add your stage to that list.
 *
 * If you want to code Events, you can either code it on a Stage file or on PlayState, if you're doing the latter, search for:
 *
 * "function eventPushed" - Only called *one time* when the game loads, use it for precaching events that use the same assets, no matter the values
 * "function eventPushedUnique" - Called one time per event, use it for precaching events that uses different assets based on its values
 * "function eventEarlyTrigger" - Used for making your event start a few MILLISECONDS earlier
 * "function triggerEvent" - Called when the song hits your event's timestamp, this is probably what you were looking for
**/
class PlayState extends MusicBeatState
{
	public static var STRUM_X = 42;
	public static var STRUM_X_MIDDLESCROLL = -278;

	public static var ratingStuff:Array<Dynamic> = [
		['You Suck!', 0.2], //From 0% to 19%
		['Shit', 0.4], //From 20% to 39%
		['Bad', 0.5], //From 40% to 49%
		['Bruh', 0.6], //From 50% to 59%
		['Meh', 0.69], //From 60% to 68%
		['Nice', 0.7], //69%
		['Good', 0.8], //From 70% to 79%
		['Great', 0.9], //From 80% to 89%
		['Sick!', 1], //From 90% to 99%
		['Perfect!!', 1] //The value on this one isn't used actually, since Perfect is always "1"
	];

	//event variables
	private var isCameraOnForcedPos:Bool = false;

	public var boyfriendMap:Map<String, Character> = new Map<String, Character>();
	public var dadMap:Map<String, Character> = new Map<String, Character>();
	public var gfMap:Map<String, Character> = new Map<String, Character>();
	public var variables:Map<String, Dynamic> = new Map<String, Dynamic>();

	#if HSCRIPT_ALLOWED
	public var hscriptArray:Array<HScript> = [];
	public var instancesExclude:Array<String> = [];
	#end

	#if LUA_ALLOWED
	public var modchartTweens:Map<String, FlxTween> = new Map<String, FlxTween>();
	public var modchartSprites:Map<String, ModchartSprite> = new Map<String, ModchartSprite>();
	public var modchartTimers:Map<String, FlxTimer> = new Map<String, FlxTimer>();
	public var modchartSounds:Map<String, FlxSound> = new Map<String, FlxSound>();
	public var modchartTexts:Map<String, FlxText> = new Map<String, FlxText>();
	public var modchartSaves:Map<String, FlxSave> = new Map<String, FlxSave>();
	#end

	public var BF_X:Float = 770;
	public var BF_Y:Float = 100;
	public var DAD_X:Float = 100;
	public var DAD_Y:Float = 100;
	public var GF_X:Float = 400;
	public var GF_Y:Float = 130;

	public var songSpeedTween:FlxTween;
	public var songSpeed(default, set):Float = 1;
	public var songSpeedType:String = "multiplicative";
	public var noteKillOffset:Float = 350;

	public var playbackRate(default, set):Float = 1;

	public var boyfriendGroup:FlxSpriteGroup;
	public var dadGroup:FlxSpriteGroup;
	public var gfGroup:FlxSpriteGroup;
	public static var curStage:String = '';
	public static var stageUI:String = "normal";
	public static var isPixelStage(get, never):Bool;

	@:noCompletion
	static function get_isPixelStage():Bool
		return stageUI == "pixel" || stageUI.endsWith("-pixel");

	public static var SONG:SwagSong = null;
	public static var isStoryMode:Bool = false;
	public static var storyWeek:Int = 0;
	public static var storyPlaylist:Array<String> = [];
	public static var storyDifficulty:Int = 1;

	public var spawnTime:Float = 2000;

	public var inst:FlxSound;
	public var vocals:FlxSound;
	public var opponentVocals:FlxSound;

	public var dad:Character = null;
	public var gf:Character = null;
	public var boyfriend:Character = null;

	public var notes:FlxTypedGroup<Note>;
	public var spNoteLayer:SpNoteLayer;   // v261：TE 式绘制层跳过（实验）
	public var unspawnNotes:Array<Note> = [];

	// ===== Optimization Pack =====
	var hideOverlapped:Float = 0.0;
	var _overlapLastY:Array<Float> = [];
	public var eventNotes:Array<EventNote> = [];

	public var camFollow:FlxObject;
	private static var prevCamFollow:FlxObject;

	public var strumLineNotes:FlxTypedGroup<StrumNote>;
	public var opponentStrums:FlxTypedGroup<StrumNote>;
	public var playerStrums:FlxTypedGroup<StrumNote>;
	public var grpNoteSplashes:FlxTypedGroup<NoteSplash>;

	// v277：更好的长条特效 —— JSE 式长按持续喷溅（8 条：0-3 我方，4-7 对方）
	public var grpHoldSplashes:FlxTypedGroup<SustainSplash>;
	var spHoldHitDbg:Int = 0;   // v280 诊断计数
	var spSplashDbg:Int = 0;    // v347 短喷溅诊断计数
	var spHoldTickDbg:Int = 0;  // v280 诊断计数
	var spHoldSplashLane:Array<SustainSplash> = [for (i in 0...64) (null : SustainSplash)];

	public var camZooming:Bool = false;
	var spOrphanZoom:Float = 0;   // v262：镜头卡在放大状态的累计时间
	public var camZoomingMult:Float = 1;
	public var camZoomingDecay:Float = 1;
	private var curSong:String = "";

	public var gfSpeed:Int = 1;
	public var health(default, set):Float = 1;
	public var combo:Int = 0;
	public var songNotes:Int = 0;   // Notes 计数：bot 跟 combo 同步；手打为各判定命中数之和

	// ===== Native HUD（从 HUD_botplay_NPS 移植）=====
	public var oppHits:Int = 0;
	public var notesPlayerTotal:Int = 0;
	public var notesOppTotal:Int = 0;
	public var maxComboSeen:Int = 0;
	public var perfects:Int = 0;                // Perfect 判定命中数（手打）

	private var hudTexts:Array<FlxText> = [];
	private var hudBuckets:Array<Int> = [0,0,0,0,0,0,0,0,0,0];
	private var hudOppBuckets:Array<Int> = [0,0,0,0,0,0,0,0,0,0];
	private var hudBucketIdx:Int = 0;
	private var hudNps:Int = 0;
	private var hudNpsMax:Int = 0;
	private var hudOppNps:Int = 0;
	private var hudOppNpsMax:Int = 0;
	// v242：TE 风格 NPS（Float，保留小数；HUD 仍取整显示；同时 setOnScripts 暴露给脚本）
	private var spNpsCur:Float = 0;
	private var spOppNpsCur:Float = 0;
	private var spNpsMaxF:Float = 0;
	private var spOppNpsMaxF:Float = 0;
	// v243：血条正上方统计面板（0-2 行 NPS，第 3 行 Rendered/Skipped）
	private var v243Texts:Array<FlxText> = [];
	private var v243Last:Array<String> = ['', '', '', ''];
	private var v243Rendered:Int = 0;
	private var v243Skipped:Int = 0;
	private var v243MaxRendered:Int = 0;
	private var v243MaxSkipped:Int = 0;
	private var v243SkipFrame:Int = 0;
	private var v243SumMax:Float = 0;
	// v250：普通模式手打我方的精准 NPS —— 记录每次命中的「歌曲时间(ms) + 1000」，
	// 每帧遍历删掉 < 当前歌曲时间的过期项，列表项目数就是当前 NPS。
	private var v250HitExpire:Array<Float> = [];
	private var v250LastT:Float = 0;
	// v252：我方「击中的Note」独立计数 —— 和成绩记账（songHits，练习模式 / 评级关闭时不加）解耦，
	// 只要真的打中一颗非长条音符就 +1。HUD 第一行显示它，练习模式下也不会一直是 0。
	private var v252Hits:Int = 0;
	private var hudLastHits:Int = 0;
	private var hudLastOpp:Int = 0;
	private var hudCountPtr:Int = 0;
	private var hudCounted:Bool = true;
	private var hudLastTxt:String = '';

	// ===== 超级性能模式：箭头/按钮打击特效 =====
	// 每帧只在已有的 note 循环里置位（不额外遍历），循环结束后每侧最多 4 次 playAnim。
	private var spFxMaskP:Int = 0;
	private var spFxMaskO:Int = 0;
	// 每条轨（0..3 我方 / 4..7 对手）最近一次“有音符打到判定线”距今的秒数。
	// 换手时没在唱的那一侧会自然超时回 static，不会被对面拖着一直按着。
	private var spLaneAge:Array<Float> = [for (i in 0...64) 9.0];
	private var spFxOn:Bool = false;     // 本帧是否需要命中记账（箭头特效或角色唱歌动画任一开启）
	private var spSingFrameP:Int = -1;       // 我方上次播 sing 的帧号（每帧最多一次）
	private var spSingFrameO:Int = -1;       // 对手上次播 sing 的帧号
	private var spFrameId:Int = 0;           // 帧计数器
	private var spSingLaneP:Int = -1;
	private var spSingLaneO:Int = -1;



	public var healthBar:Bar;
	public var timeBar:Bar;
	var songPercent:Float = 0;

	public var ratingsData:Array<Rating> = Rating.loadDefault();

	private var generatedMusic:Bool = false;
	public var endingSong:Bool = false;
	public var startingSong:Bool = false;
	private var updateTime:Bool = true;
	public static var changedDifficulty:Bool = false;
	public static var chartingMode:Bool = false;

	//Gameplay settings
	public var healthGain:Float = 1;
	public var healthLoss:Float = 1;

	public var guitarHeroSustains:Bool = false;
	public var instakillOnMiss:Bool = false;
	public var cpuControlled:Bool = false;
	public var practiceMode:Bool = false;

	public var botplaySine:Float = 0;
	public var botplayTxt:FlxText;

	// ===== v192 游玩对手谱面 =====
	// 开启后对手侧的音符也归玩家判定（mustPress = true），但位置/角色/箭头仍留在对手侧。
	// 用对象表标记而不是给 Note 加字段：Note.hx 不在构建脚本的补丁列表里，
	// 给它加字段就得改 workflow，那会直接触发一轮构建。
	public var oppChartPlay:Bool = false;
	public static var oppLaneNotes:haxe.ds.ObjectMap<Note, Bool> = new haxe.ds.ObjectMap<Note, Bool>();
	public static inline function isOppLane(n:Note):Bool return n != null && oppLaneNotes.exists(n);
	// v194：开启对手谱面时，自己侧音符转成自动播放（位置仍在玩家侧、由 boyfriend 唱）
	public static var selfLaneNotes:haxe.ds.ObjectMap<Note, Bool> = new haxe.ds.ObjectMap<Note, Bool>();
	public static inline function isSelfLane(n:Note):Bool return n != null && selfLaneNotes.exists(n);

	public var iconP1:HealthIcon;
	public var iconP2:HealthIcon;
	public var camHUD:FlxCamera;
	public var camGame:FlxCamera;
	public var camOther:FlxCamera;
	public var cameraSpeed:Float = 1;

	// 64 位计数：Float(double) 可精确表示到 2^53，足够 10 亿~万亿级分数
	public var songScore:Float = 0;
	public var songHits:Int = 0;

	public var songMisses:Int = 0;
	public var scoreTxt:FlxText;
	// v186：内存采样搬到 FPSCounter 内部常驻执行，PlayState 不再持有采样状态
	var timeTxt:FlxText;
	var scoreTxtTween:FlxTween;

	public static var campaignScore:Float = 0;
	public static var campaignMisses:Int = 0;
	public static var seenCutscene:Bool = false;
	public static var deathCounter:Int = 0;

	public var defaultCamZoom:Float = 1.05;

	// how big to stretch the pixel art assets
	public static var daPixelZoom:Float = 6;
	private var singAnimations:Array<String> = ['singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];

	public var inCutscene:Bool = false;
	public var skipCountdown:Bool = false;
	var songLength:Float = 0;

	public var boyfriendCameraOffset:Array<Float> = null;
	public var opponentCameraOffset:Array<Float> = null;
	public var girlfriendCameraOffset:Array<Float> = null;

	#if DISCORD_ALLOWED
	// Discord RPC variables
	var storyDifficultyText:String = "";
	var detailsText:String = "";
	var detailsPausedText:String = "";
	#end

	//Achievement shit
	var keysPressed:Array<Int> = [];
	var boyfriendIdleTime:Float = 0.0;
	var boyfriendIdled:Bool = false;

	// Lua shit
	public static var instance:PlayState;
	#if LUA_ALLOWED public var luaArray:Array<FunkinLua> = []; #end

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	private var luaDebugGroup:FlxTypedGroup<psychlua.DebugLuaText>;
	#end
	public var introSoundsSuffix:String = '';

	// Less laggy controls
	private var keysArray:Array<String>;
	public var songName:String;

	// Callbacks for stages
	public var startCallback:Void->Void = null;
	public var endCallback:Void->Void = null;

	override public function create()
	{
		//trace('Playback Rate: ' + playbackRate);
		Paths.clearStoredMemory();

		// ===== Optimization Pack: 进入谱面时关 GC（按设置）=====
		if (ClientPrefs.data.disableGC) MemoryUtil.disable();

		hideOverlapped = ClientPrefs.data.hideOverlapped;
		while (_overlapLastY.length < 64)
			_overlapLastY.push(-1e9);

		startCallback = startCountdown;
		endCallback = endSong;

		// for lua
		instance = this;

		PauseSubState.songName = null; //Reset to default
		playbackRate = ClientPrefs.getGameplaySetting('songspeed');

		keysArray = [
			'note_left',
			'note_down',
			'note_up',
			'note_right'
		];

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();

		// Gameplay settings
		healthGain = ClientPrefs.getGameplaySetting('healthgain');
		healthLoss = ClientPrefs.getGameplaySetting('healthloss');
		instakillOnMiss = ClientPrefs.getGameplaySetting('instakill');
		practiceMode = ClientPrefs.getGameplaySetting('practice');
		cpuControlled = ClientPrefs.getGameplaySetting('botplay');
		oppChartPlay = ClientPrefs.getGameplaySetting('opponentplay') == true;
		oppLaneNotes.clear();
		selfLaneNotes.clear();
		guitarHeroSustains = ClientPrefs.data.guitarHeroSustains;

		// var gameCam:FlxCamera = FlxG.camera;
		camGame = initPsychCamera();
		camHUD = new FlxCamera();
		camOther = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		camOther.bgColor.alpha = 0;

		FlxG.cameras.add(camHUD, false);
		FlxG.cameras.add(camOther, false);
		grpNoteSplashes = new FlxTypedGroup<NoteSplash>();
		// v277：长按持续喷溅组（池化复用，最多 8 条同时在）
		grpHoldSplashes = new FlxTypedGroup<SustainSplash>();
		for (i in 0...MultiK.laneSlots()) spHoldSplashLane[i] = null;

		persistentUpdate = true;
		persistentDraw = true;

		if (SONG == null)
			SONG = Song.loadFromJson('tutorial');
		else if (ChartCache.forceReloadFromCache && ChartCache.stubJson.length > 0)
		{
			// v256：从谱面编辑器直接进游戏时，SONG 是编辑器里的完整内存谱（亿级就是一整棵
			// sectionNotes 树）。这里改按刚写好的 hcc 缓存重新装载，否则会回落成 json 全量生成。
			// 此刻 FlxG.state 已经是 PlayState，不会命中「编辑器强制完整解析」。
			ChartCache.forceReloadFromCache = false;
			var v256Json:String = ChartCache.stubJson;
			var v256Folder:String = ChartCache.stubFolder;
			ChartCache.clear();
			trace('[Song] reload from hcc (editor exit) ' + v256Json);
			SONG = Song.loadFromJson(v256Json, v256Folder);
		}
		else if (!ChartCache.active && ChartCache.stubJson.length > 0 && isStubSong(SONG))
		{
			// v210：这里只认「空占位谱」。以前试过「开 hcc 就无脑重挂」，结果重启歌曲时
			// 会把一首本来有音符的谱换成缓存里的空表（total=0），直接变成没谱面、只有音乐和倒计时。
			// 重开歌曲 / 进设置返回时 SONG 还是上次那份缓存占位谱，而缓存表已在 destroy 清掉。
			// 这里按上次的 json 名和目录重新挂一次，否则谱面会是空的。
			// v196：多一道 isStubSong 检查 —— 只有「确实没有任何音符的占位谱」才重载，
			// 免得切换歌曲时把上一首的缓存谱硬塞回来。
			trace('[Song] reload stub ' + ChartCache.stubJson);
			SONG = Song.loadFromJson(ChartCache.stubJson, ChartCache.stubFolder);
		}

		Conductor.mapBPMChanges(SONG);
		Conductor.bpm = SONG.bpm;
		// v319：多 K —— 从谱面自己的 keyCount / mania 读每侧列数，并确认 chip 材质在不在
		MultiK.syncFromSong(SONG);
		MultiK.checkSkin();
		// v321：多 K 的键位表（n <= 4 / 关掉多 K 时与原版四项完全一致），键位已在 syncFromSong 里注册好
		keysArray = MultiK.laneBinds();
		// v321：strumsBlocked 是按 lane 索引读的，9 列不补齐会读到 null（虽然 !null 恰好为真，别指望它）
		if (strumsBlocked.length < MultiK.laneCount())
			for (i in 0...MultiK.laneCount()) strumsBlocked.push(false);
		if (MultiK.on())
		{
			// 多 K 只走 json：HCC 缓存（pack 只有 2bit lane）与超级性能模式在这里再兜一次，
			// 防止有人直接改存档绕过了设置页的联动
			ClientPrefs.data.cacheCharts = false;
			ClientPrefs.data.superPerf = false;
		}


		#if DISCORD_ALLOWED
		// String that contains the mode defined here so it isn't necessary to call changePresence for each mode
		storyDifficultyText = Difficulty.getString();

		if (isStoryMode)
			detailsText = "Story Mode: " + WeekData.getCurrentWeek().weekName;
		else
			detailsText = "Freeplay";

		// String for when the game is paused
		detailsPausedText = "Paused - " + detailsText;
		#end

		GameOverSubstate.resetVariables();
		songName = Paths.formatToSongPath(SONG.song);
		if(SONG.stage == null || SONG.stage.length < 1) {
			SONG.stage = StageData.vanillaSongStage(songName);
		}
		curStage = SONG.stage;

		// v195：重开歌曲 / 从暂停设置直接回场时不会经过 LoadingState，level 目录就没被消费，
		// 舞台资源会按上一次的目录去找（找不到 → 纯黑）。这里补一次消费。
		if (StageData.forceNextDirectory != null)
		{
			Paths.setCurrentLevel(StageData.forceNextDirectory);
			trace('[Stage] late apply level dir: ' + StageData.forceNextDirectory);
			StageData.forceNextDirectory = null;
		}

		var stageData:StageFile = StageData.getStageFile(curStage);
		if(stageData == null) { //Stage couldn't be found, create a dummy stage for preventing a crash
			stageData = StageData.dummy();
		}

		defaultCamZoom = stageData.defaultZoom;

		stageUI = "normal";
		if (stageData.stageUI != null && stageData.stageUI.trim().length > 0)
			stageUI = stageData.stageUI;
		else {
			if (stageData.isPixelStage)
				stageUI = "pixel";
		}

		BF_X = stageData.boyfriend[0];
		BF_Y = stageData.boyfriend[1];
		GF_X = stageData.girlfriend[0];
		GF_Y = stageData.girlfriend[1];
		DAD_X = stageData.opponent[0];
		DAD_Y = stageData.opponent[1];

		if(stageData.camera_speed != null)
			cameraSpeed = stageData.camera_speed;

		boyfriendCameraOffset = stageData.camera_boyfriend;
		if(boyfriendCameraOffset == null) //Fucks sake should have done it since the start :rolling_eyes:
			boyfriendCameraOffset = [0, 0];

		opponentCameraOffset = stageData.camera_opponent;
		if(opponentCameraOffset == null)
			opponentCameraOffset = [0, 0];

		girlfriendCameraOffset = stageData.camera_girlfriend;
		if(girlfriendCameraOffset == null)
			girlfriendCameraOffset = [0, 0];

		boyfriendGroup = new FlxSpriteGroup(BF_X, BF_Y);
		dadGroup = new FlxSpriteGroup(DAD_X, DAD_Y);
		gfGroup = new FlxSpriteGroup(GF_X, GF_Y);

		var stageMade:Bool = false;
		switch (curStage)
		{
			case 'stage': new states.stages.StageWeek1(); stageMade = true; //Week 1
			case 'spooky': new states.stages.Spooky(); stageMade = true; //Week 2
			case 'philly': new states.stages.Philly(); stageMade = true; //Week 3
			case 'limo': new states.stages.Limo(); stageMade = true; //Week 4
			case 'mall': new states.stages.Mall(); stageMade = true; //Week 5 - Cocoa, Eggnog
			case 'mallEvil': new states.stages.MallEvil(); stageMade = true; //Week 5 - Winter Horrorland
			case 'school': new states.stages.School(); stageMade = true; //Week 6 - Senpai, Roses
			case 'schoolEvil': new states.stages.SchoolEvil(); stageMade = true; //Week 6 - Thorns
			case 'tank': new states.stages.Tank(); stageMade = true; //Week 7 - Ugh, Guns, Stress
		}
		// v195：自定义舞台的背景完全靠 stages/<name>.lua|.hx 去建；脚本不存在时以前就是一片黑，
		// 这里兜底一个 Week1 舞台，至少不会让人以为游戏坏了。
		if (!stageMade && !stageScriptExists(curStage))
		{
			trace('[Stage] 找不到 stages/' + curStage + '.lua|.hx，用默认舞台兜底');
			new states.stages.StageWeek1();
		}

		if(isPixelStage) {
			introSoundsSuffix = '-pixel';
		}

		add(gfGroup);
		add(dadGroup);
		add(boyfriendGroup);

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		luaDebugGroup = new FlxTypedGroup<psychlua.DebugLuaText>();
		luaDebugGroup.cameras = [camOther];
		add(luaDebugGroup);
		#end

		// "GLOBAL" SCRIPTS
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'scripts/'))
			for (file in FileSystem.readDirectory(folder))
			{
				#if LUA_ALLOWED
				if(file.toLowerCase().endsWith('.lua'))
					new FunkinLua(folder + file);
				#end

				#if HSCRIPT_ALLOWED
				if(file.toLowerCase().endsWith('.hx'))
					initHScript(folder + file);
				#end
			}
		#end

		// STAGE SCRIPTS
		#if LUA_ALLOWED
		startLuasNamed('stages/' + curStage + '.lua');
		#end

		#if HSCRIPT_ALLOWED
		startHScriptsNamed('stages/' + curStage + '.hx');
		#end

		if (!stageData.hide_girlfriend)
		{
			if(SONG.gfVersion == null || SONG.gfVersion.length < 1) SONG.gfVersion = 'gf'; //Fix for the Chart Editor
			gf = new Character(0, 0, SONG.gfVersion);
			startCharacterPos(gf);
			gf.scrollFactor.set(0.95, 0.95);
			gfGroup.add(gf);
			startCharacterScripts(gf.curCharacter);
		}

		dad = new Character(0, 0, SONG.player2);
		startCharacterPos(dad, true);
		dadGroup.add(dad);
		startCharacterScripts(dad.curCharacter);

		boyfriend = new Character(0, 0, SONG.player1, true);
		startCharacterPos(boyfriend);
		boyfriendGroup.add(boyfriend);
		startCharacterScripts(boyfriend.curCharacter);

		var camPos:FlxPoint = FlxPoint.get(girlfriendCameraOffset[0], girlfriendCameraOffset[1]);
		if(gf != null)
		{
			camPos.x += gf.getGraphicMidpoint().x + gf.cameraPosition[0];
			camPos.y += gf.getGraphicMidpoint().y + gf.cameraPosition[1];
		}

		if(dad.curCharacter.startsWith('gf')) {
			dad.setPosition(GF_X, GF_Y);
			if(gf != null)
				gf.visible = false;
		}
		stagesFunc(function(stage:BaseStage) stage.createPost());

		comboGroup = new FlxSpriteGroup();
		add(comboGroup);
		noteGroup = new FlxTypedGroup<FlxBasic>();
		add(noteGroup);
		uiGroup = new FlxSpriteGroup();
		add(uiGroup);

		Conductor.songPosition = -5000 / Conductor.songPosition;
		var showTime:Bool = (ClientPrefs.data.timeBarType != 'Disabled');
		timeTxt = new FlxText(STRUM_X + (FlxG.width / 2) - 248, 19, 400, "", 32);
		timeTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		timeTxt.scrollFactor.set();
		timeTxt.alpha = 0;
		timeTxt.borderSize = 2;
		timeTxt.visible = updateTime = showTime;
		if(ClientPrefs.data.downScroll) timeTxt.y = FlxG.height - 44;
		if(ClientPrefs.data.timeBarType == 'Song Name') timeTxt.text = SONG.song;

		timeBar = new Bar(0, timeTxt.y + (timeTxt.height / 4), 'timeBar', function() return songPercent, 0, 1);
		timeBar.scrollFactor.set();
		timeBar.screenCenter(X);
		timeBar.alpha = 0;
		timeBar.visible = showTime;
		uiGroup.add(timeBar);
		uiGroup.add(timeTxt);

		strumLineNotes = new FlxTypedGroup<StrumNote>();
		noteGroup.add(strumLineNotes);

		if(ClientPrefs.data.timeBarType == 'Song Name')
		{
			timeTxt.size = 24;
			timeTxt.y += 3;
		}

		var splash:NoteSplash = new NoteSplash(100, 100);
		grpNoteSplashes.add(splash);
		splash.alpha = 0.000001; //cant make it invisible or it won't allow precaching

		// v347：把三档喷溅相关的开关状态落一行日志，配合 splash_debug.txt 直接判「不出」是哪一层挡的
		NoteSplash.dbgReset();
		NoteSplash.dbg('开局 splashFx=' + ClientPrefs.data.splashFx
			+ ' spSplashFx=' + ClientPrefs.data.spSplashFx
			+ ' betterHold=' + ClientPrefs.data.spBetterHoldSplash
			+ ' alpha=' + ClientPrefs.data.splashAlpha
			+ ' superPerf=' + ClientPrefs.data.superPerf
			+ ' multiK=' + MultiK.on() + ' lanes=' + MultiK.laneCount());

		// v277：长条喷溅预建一条，把图集提前读进内存，避免第一次长按卡一下
		var holdPre:SustainSplash = new SustainSplash();
		grpHoldSplashes.add(holdPre);
		holdPre.alpha = 0.000001;
		holdPre.kill();

		opponentStrums = new FlxTypedGroup<StrumNote>();
		playerStrums = new FlxTypedGroup<StrumNote>();

		generateSong(SONG.song);

		// v263：假物量预演 —— 运行时扫一遍，结果只放内存，不写 .hcc、不升版本。
		//  WR 模式（默认关）打开时整段跳过，分母直接用真实颗数。
		//  数据文件名固定为 noteMultiplier.json（功能命名，与 events.json 区分）。
		NoteMultiplier.reset();
		// v307：不再要求 ChartCache.active —— 那只在大谱面走流式缓存时才为 true，
		// 普通谱面被它挡在外面，就是「假物量不生效」的根因。现在有表扫表，
		// 没表直接扫 unspawnNotes（generateSong 刚建好的队列）。
		if (!ClientPrefs.data.wrMode)
		{
			var v263Folder:String = ChartCache.key;
			var v263Slash:Int = v263Folder.indexOf('/');
			if (v263Slash > 0) v263Folder = v263Folder.substr(0, v263Slash);
			if (v263Folder.length < 1) v263Folder = Paths.formatToSongPath(SONG.song);
			if (NoteMultiplier.load(v263Folder) && NoteMultiplier.preset(oppChartPlay, unspawnNotes))
			{
				// v315：generateSong 已经跑完了，此刻每一颗的 noteMul 还是 1，必须在这里补分配一次。
				// 不补的话就是「分母放大了、分子只有 +1」，永远到不了 100%。
				NoteMultiplier.applyToNotes(unspawnNotes);
				trace('[NoteMultiplier] ' + NoteMultiplier.describe());
			}
		}

		// v299：喷溅挪到最后加（见 notes 之后），这里不再加 —— 否则会被 notes 盖住

		camFollow = new FlxObject(0, 0, 1, 1);
		camFollow.setPosition(camPos.x, camPos.y);
		camPos.put();

		if (prevCamFollow != null)
		{
			camFollow = prevCamFollow;
			prevCamFollow = null;
		}
		add(camFollow);

		FlxG.camera.follow(camFollow, LOCKON, 0);
		FlxG.camera.zoom = defaultCamZoom;
		FlxG.camera.snapToTarget();

		FlxG.worldBounds.set(0, 0, FlxG.width, FlxG.height);
		moveCameraSection();

		healthBar = new Bar(0, FlxG.height * (!ClientPrefs.data.downScroll ? 0.89 : 0.11), 'healthBar', function() return health, 0, 2);
		healthBar.screenCenter(X);
		healthBar.leftToRight = false;
		healthBar.scrollFactor.set();
		healthBar.visible = !ClientPrefs.data.hideHud;
		healthBar.alpha = ClientPrefs.data.healthBarAlpha;
		reloadHealthBarColors();
		uiGroup.add(healthBar);

		iconP1 = new HealthIcon(boyfriend.healthIcon, true);
		iconP1.y = healthBar.y - 75;
		iconP1.visible = !ClientPrefs.data.hideHud;
		iconP1.alpha = ClientPrefs.data.healthBarAlpha;
		uiGroup.add(iconP1);

		iconP2 = new HealthIcon(dad.healthIcon, false);
		iconP2.y = healthBar.y - 75;
		iconP2.visible = !ClientPrefs.data.hideHud;
		iconP2.alpha = ClientPrefs.data.healthBarAlpha;
		uiGroup.add(iconP2);

		scoreTxt = new FlxText(0, healthBar.y + 40, FlxG.width, "", 20);
		scoreTxt.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		scoreTxt.scrollFactor.set();
		scoreTxt.borderSize = 1.25;
		scoreTxt.visible = !ClientPrefs.data.hideHud;
		updateScore(false);
		uiGroup.add(scoreTxt);

		// 内存峰值：由 FPSCounter 常驻采样、整个进程累计（v189 起不再每首清零），
		// 进谱面时这里不需要做任何重置

		createNativeHUD();


		botplayTxt = new FlxText(400, timeBar.y + 55, FlxG.width - 800, "BOTPLAY", 32);
		botplayTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		botplayTxt.scrollFactor.set();
		botplayTxt.borderSize = 1.25;
		botplayTxt.visible = cpuControlled;
		uiGroup.add(botplayTxt);
		if(ClientPrefs.data.downScroll)
			botplayTxt.y = timeBar.y - 78;

		uiGroup.cameras = [camHUD];
		noteGroup.cameras = [camHUD];
		comboGroup.cameras = [camHUD];

		// 超级性能模式：假 Note 池在开谱前就建好，避免爆发前那一下分配卡顿
		if (ClientPrefs.data.superPerf && ChartCache.active)
		{
			spInitFakeNotes();
			for (i in 0...SP_FAKE_COUNT) spFakeAt(i);
		}

		startingSong = true;

		// ===== 手机版移植：暂停键 + 触屏判定区 =====
		if (false) // 桌面版：不创建手机暂停键
		{
			var pauseButton = new mobile.backend.PauseButton(0, 0, function()
			{
				var ret:Dynamic = callOnScripts('onPause', null, true);
				if(ret != LuaUtils.Function_Stop) openPauseMenu();
			});
			add(pauseButton);
		}
		// addMobileControls(false); // 桌面版：不挂载游玩虚拟按键
		if (hitbox != null) hitbox.visible = false;

		#if LUA_ALLOWED
		for (notetype in noteTypes)
			startLuasNamed('custom_notetypes/' + notetype + '.lua');
		for (event in eventsPushed)
			startLuasNamed('custom_events/' + event + '.lua');
		#end

		#if HSCRIPT_ALLOWED
		for (notetype in noteTypes)
			startHScriptsNamed('custom_notetypes/' + notetype + '.hx');
		for (event in eventsPushed)
			startHScriptsNamed('custom_events/' + event + '.hx');
		#end
		noteTypes = null;
		eventsPushed = null;

		if(eventNotes.length > 1)
		{
			for (event in eventNotes) event.strumTime -= eventEarlyTrigger(event);
			eventNotes.sort(sortByTime);
		}

		// SONG SPECIFIC SCRIPTS
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'data/$songName/'))
			for (file in FileSystem.readDirectory(folder))
			{
				#if LUA_ALLOWED
				if(file.toLowerCase().endsWith('.lua'))
					new FunkinLua(folder + file);
				#end

				#if HSCRIPT_ALLOWED
				if(file.toLowerCase().endsWith('.hx'))
					initHScript(folder + file);
				#end
			}
		#end

		startCallback();
		RecalculateRating();

		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
		FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, onKeyRelease);

		//PRECACHING THINGS THAT GET USED FREQUENTLY TO AVOID LAGSPIKES
		if(ClientPrefs.data.hitsoundVolume > 0) Paths.sound('hitsound');
		for (i in 1...4) Paths.sound('missnote$i');
		Paths.image('alphabet');

		if (PauseSubState.songName != null)
			Paths.music(PauseSubState.songName);
		else if(Paths.formatToSongPath(ClientPrefs.data.pauseMusic) != 'none')
			Paths.music(Paths.formatToSongPath(ClientPrefs.data.pauseMusic));

		resetRPC();

		callOnScripts('onCreatePost');

		cacheCountdown();
		cachePopUpScore();

		super.create();
		Paths.clearUnusedMemory();

		if(eventNotes.length < 1) checkEventNote();

		// ===== 渲染模式：本首歌逐帧渲染成 MP4（设置里打开才会生效）=====
		RenderRecorder.begin(SONG.song);
		// ===== 录制模式（v208）：正常游玩时实时录屏 =====
		LiveRecorder.begin(SONG.song);
	}

	function set_songSpeed(value:Float):Float
	{
		if(generatedMusic)
		{
			var ratio:Float = value / songSpeed; //funny word huh
			if(ratio != 1)
			{
				for (note in notes.members) note.resizeByRatio(ratio);
				for (note in unspawnNotes) note.resizeByRatio(ratio);
			}
		}
		songSpeed = value;
		noteKillOffset = Math.max(Conductor.stepCrochet, 350 / songSpeed * playbackRate);
		return value;
	}

	function set_playbackRate(value:Float):Float
	{
		#if FLX_PITCH
		if(generatedMusic)
		{
			vocals.pitch = value;
			opponentVocals.pitch = value;
			FlxG.sound.music.pitch = value;

			var ratio:Float = playbackRate / value; //funny word huh
			if(ratio != 1)
			{
				for (note in notes.members) note.resizeByRatio(ratio);
				for (note in unspawnNotes) note.resizeByRatio(ratio);
			}
		}
		playbackRate = value;
		FlxG.animationTimeScale = value;
		Conductor.safeZoneOffset = (ClientPrefs.data.safeFrames / 60) * 1000 * value;
		setOnScripts('playbackRate', playbackRate);
		#else
		playbackRate = 1.0; // ensuring -Crow
		#end
		return playbackRate;
	}

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	public function addTextToDebug(text:String, color:FlxColor) {
		var newText:psychlua.DebugLuaText = luaDebugGroup.recycle(psychlua.DebugLuaText);
		newText.text = text;
		newText.color = color;
		newText.disableTime = 6;
		newText.alpha = 1;
		newText.setPosition(10, 8 - newText.height);

		luaDebugGroup.forEachAlive(function(spr:psychlua.DebugLuaText) {
			spr.y += newText.height + 2;
		});
		luaDebugGroup.add(newText);

		Sys.println(text);
	}
	#end

	public function reloadHealthBarColors() {
		healthBar.setColors(FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]),
			FlxColor.fromRGB(boyfriend.healthColorArray[0], boyfriend.healthColorArray[1], boyfriend.healthColorArray[2]));
	}

	public function addCharacterToList(newCharacter:String, type:Int) {
		switch(type) {
			case 0:
				if(!boyfriendMap.exists(newCharacter)) {
					var newBoyfriend:Character = new Character(0, 0, newCharacter, true);
					boyfriendMap.set(newCharacter, newBoyfriend);
					boyfriendGroup.add(newBoyfriend);
					startCharacterPos(newBoyfriend);
					newBoyfriend.alpha = 0.00001;
					startCharacterScripts(newBoyfriend.curCharacter);
				}

			case 1:
				if(!dadMap.exists(newCharacter)) {
					var newDad:Character = new Character(0, 0, newCharacter);
					dadMap.set(newCharacter, newDad);
					dadGroup.add(newDad);
					startCharacterPos(newDad, true);
					newDad.alpha = 0.00001;
					startCharacterScripts(newDad.curCharacter);
				}

			case 2:
				if(gf != null && !gfMap.exists(newCharacter)) {
					var newGf:Character = new Character(0, 0, newCharacter);
					newGf.scrollFactor.set(0.95, 0.95);
					gfMap.set(newCharacter, newGf);
					gfGroup.add(newGf);
					startCharacterPos(newGf);
					newGf.alpha = 0.00001;
					startCharacterScripts(newGf.curCharacter);
				}
		}
	}

	function startCharacterScripts(name:String)
	{
		// Lua
		#if LUA_ALLOWED
		var doPush:Bool = false;
		var luaFile:String = 'characters/$name.lua';
		#if MODS_ALLOWED
		var replacePath:String = Paths.modFolders(luaFile);
		if(FileSystem.exists(replacePath))
		{
			luaFile = replacePath;
			doPush = true;
		}
		else
		{
			luaFile = Paths.getSharedPath(luaFile);
			if(FileSystem.exists(luaFile))
				doPush = true;
		}
		#else
		luaFile = Paths.getSharedPath(luaFile);
		if(Assets.exists(luaFile)) doPush = true;
		#end

		if(doPush)
		{
			for (script in luaArray)
			{
				if(script.scriptName == luaFile)
				{
					doPush = false;
					break;
				}
			}
			if(doPush) new FunkinLua(luaFile);
		}
		#end

		// HScript
		#if HSCRIPT_ALLOWED
		var doPush:Bool = false;
		var scriptFile:String = 'characters/' + name + '.hx';
		#if MODS_ALLOWED
		var replacePath:String = Paths.modFolders(scriptFile);
		if(FileSystem.exists(replacePath))
		{
			scriptFile = replacePath;
			doPush = true;
		}
		else
		#end
		{
			scriptFile = Paths.getSharedPath(scriptFile);
			if(FileSystem.exists(scriptFile))
				doPush = true;
		}

		if(doPush)
		{
			if(SScript.global.exists(scriptFile))
				doPush = false;

			if(doPush) initHScript(scriptFile);
		}
		#end
	}

	public function getLuaObject(tag:String, text:Bool=true):FlxSprite {
		#if LUA_ALLOWED
		if(modchartSprites.exists(tag)) return modchartSprites.get(tag);
		if(text && modchartTexts.exists(tag)) return modchartTexts.get(tag);
		if(variables.exists(tag)) return variables.get(tag);
		#end
		return null;
	}

	function startCharacterPos(char:Character, ?gfCheck:Bool = false) {
		if(gfCheck && char.curCharacter.startsWith('gf')) { //IF DAD IS GIRLFRIEND, HE GOES TO HER POSITION
			char.setPosition(GF_X, GF_Y);
			char.scrollFactor.set(0.95, 0.95);
			char.danceEveryNumBeats = 2;
		}
		char.x += char.positionArray[0];
		char.y += char.positionArray[1];
	}

	public function startVideo(name:String)
	{
		#if VIDEOS_ALLOWED
		inCutscene = true;

		var filepath:String = Paths.video(name);
		#if sys
		if(!FileSystem.exists(filepath))
		#else
		if(!OpenFlAssets.exists(filepath))
		#end
		{
			FlxG.log.warn('Couldnt find video file: ' + name);
			startAndEnd();
			return;
		}

		var video:VideoHandler = new VideoHandler();
			#if (hxCodec >= "3.0.0")
			// Recent versions
			video.play(filepath);
			video.onEndReached.add(function()
			{
				video.dispose();
				startAndEnd();
				return;
			}, true);
			#else
			// Older versions
			video.playVideo(filepath);
			video.finishCallback = function()
			{
				startAndEnd();
				return;
			}
			#end
		#else
		FlxG.log.warn('Platform not supported!');
		startAndEnd();
		return;
		#end
	}

	function startAndEnd()
	{
		if(endingSong)
			endSong();
		else
			startCountdown();
	}

	var dialogueCount:Int = 0;
	public var psychDialogue:DialogueBoxPsych;
	//You don't have to add a song, just saying. You can just do "startDialogue(DialogueBoxPsych.parseDialogue(Paths.json(songName + '/dialogue')))" and it should load dialogue.json
	public function startDialogue(dialogueFile:DialogueFile, ?song:String = null):Void
	{
		// TO DO: Make this more flexible, maybe?
		if(psychDialogue != null) return;

		if(dialogueFile.dialogue.length > 0) {
			inCutscene = true;
			psychDialogue = new DialogueBoxPsych(dialogueFile, song);
			psychDialogue.scrollFactor.set();
			if(endingSong) {
				psychDialogue.finishThing = function() {
					psychDialogue = null;
					endSong();
				}
			} else {
				psychDialogue.finishThing = function() {
					psychDialogue = null;
					startCountdown();
				}
			}
			psychDialogue.nextDialogueThing = startNextDialogue;
			psychDialogue.skipDialogueThing = skipDialogue;
			psychDialogue.cameras = [camHUD];
			add(psychDialogue);
		} else {
			FlxG.log.warn('Your dialogue file is badly formatted!');
			startAndEnd();
		}
	}

	var startTimer:FlxTimer;
	var finishTimer:FlxTimer = null;

	// For being able to mess with the sprites on Lua
	public var countdownReady:FlxSprite;
	public var countdownSet:FlxSprite;
	public var countdownGo:FlxSprite;
	public static var startOnTime:Float = 0;

	function cacheCountdown()
	{
		var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
		var introImagesArray:Array<String> = switch(stageUI) {
			case "pixel": ['${stageUI}UI/ready-pixel', '${stageUI}UI/set-pixel', '${stageUI}UI/date-pixel'];
			case "normal": ["ready", "set" ,"go"];
			default: ['${stageUI}UI/ready', '${stageUI}UI/set', '${stageUI}UI/go'];
		}
		introAssets.set(stageUI, introImagesArray);
		var introAlts:Array<String> = introAssets.get(stageUI);
		for (asset in introAlts) Paths.image(asset);

		Paths.sound('intro3' + introSoundsSuffix);
		Paths.sound('intro2' + introSoundsSuffix);
		Paths.sound('intro1' + introSoundsSuffix);
		Paths.sound('introGo' + introSoundsSuffix);
	}

	public function startCountdown()
	{
		if(startedCountdown) {
			callOnScripts('onStartCountdown');
			return false;
		}

		seenCutscene = true;
		inCutscene = false;
		var ret:Dynamic = callOnScripts('onStartCountdown', null, true);
		if(ret != LuaUtils.Function_Stop) {
			if (skipCountdown || startOnTime > 0) skipArrowStartTween = true;

			generateStaticArrows(0);
			generateStaticArrows(1);
			for (i in 0...playerStrums.length) {
				setOnScripts('defaultPlayerStrumX' + i, playerStrums.members[i].x);
				setOnScripts('defaultPlayerStrumY' + i, playerStrums.members[i].y);
			}
			for (i in 0...opponentStrums.length) {
				setOnScripts('defaultOpponentStrumX' + i, opponentStrums.members[i].x);
				setOnScripts('defaultOpponentStrumY' + i, opponentStrums.members[i].y);
				//if(ClientPrefs.data.middleScroll) opponentStrums.members[i].visible = false;
			}

			startedCountdown = true;
			Conductor.songPosition = -Conductor.crochet * 5;
			setOnScripts('startedCountdown', true);
			callOnScripts('onCountdownStarted', null);

			var swagCounter:Int = 0;
			if (startOnTime > 0) {
				clearNotesBefore(startOnTime);
				setSongTime(startOnTime - 350);
				return true;
			}
			else if (skipCountdown)
			{
				setSongTime(0);
				return true;
			}
			moveCameraSection();

			startTimer = new FlxTimer().start(Conductor.crochet / 1000 / playbackRate, function(tmr:FlxTimer)
			{
				characterBopper(tmr.loopsLeft);

				var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
				var introImagesArray:Array<String> = switch(stageUI) {
					case "pixel": ['${stageUI}UI/ready-pixel', '${stageUI}UI/set-pixel', '${stageUI}UI/date-pixel'];
					case "normal": ["ready", "set" ,"go"];
					default: ['${stageUI}UI/ready', '${stageUI}UI/set', '${stageUI}UI/go'];
				}
				introAssets.set(stageUI, introImagesArray);

				var introAlts:Array<String> = introAssets.get(stageUI);
				var antialias:Bool = (ClientPrefs.data.antialiasing && !isPixelStage);
				var tick:Countdown = THREE;

				switch (swagCounter)
				{
					case 0:
						FlxG.sound.play(Paths.sound('intro3' + introSoundsSuffix), 0.6);
						tick = THREE;
					case 1:
						countdownReady = createCountdownSprite(introAlts[0], antialias);
						FlxG.sound.play(Paths.sound('intro2' + introSoundsSuffix), 0.6);
						tick = TWO;
					case 2:
						countdownSet = createCountdownSprite(introAlts[1], antialias);
						FlxG.sound.play(Paths.sound('intro1' + introSoundsSuffix), 0.6);
						tick = ONE;
					case 3:
						countdownGo = createCountdownSprite(introAlts[2], antialias);
						FlxG.sound.play(Paths.sound('introGo' + introSoundsSuffix), 0.6);
						tick = GO;
					case 4:
						tick = START;
				}

				notes.forEachAlive(function(note:Note) {
					var oppSideN:Bool = isOppLane(note);
					if(ClientPrefs.data.opponentStrums || !oppSideN)
					{
						note.copyAlpha = false;
						note.alpha = note.multAlpha;
						if(ClientPrefs.data.middleScroll && oppSideN)
							note.alpha *= 0.35;
					}
				});

				stagesFunc(function(stage:BaseStage) stage.countdownTick(tick, swagCounter));
				callOnLuas('onCountdownTick', [swagCounter]);
				callOnHScript('onCountdownTick', [tick, swagCounter]);

				swagCounter += 1;
			}, 5);
		}
		return true;
	}

	inline private function createCountdownSprite(image:String, antialias:Bool):FlxSprite
	{
		var spr:FlxSprite = new FlxSprite().loadGraphic(Paths.image(image));
		spr.cameras = [camHUD];
		spr.scrollFactor.set();
		spr.updateHitbox();

		if (PlayState.isPixelStage)
			spr.setGraphicSize(Std.int(spr.width * daPixelZoom));

		spr.screenCenter();
		spr.antialiasing = antialias;
		insert(members.indexOf(noteGroup), spr);
		FlxTween.tween(spr, {/*y: spr.y + 100,*/ alpha: 0}, ART_CROCHET / 1000, {
			ease: FlxEase.cubeInOut,
			onComplete: function(twn:FlxTween)
			{
				remove(spr);
				spr.destroy();
			}
		});
		return spr;
	}

	public function addBehindGF(obj:FlxBasic)
	{
		insert(members.indexOf(gfGroup), obj);
	}
	public function addBehindBF(obj:FlxBasic)
	{
		insert(members.indexOf(boyfriendGroup), obj);
	}
	public function addBehindDad(obj:FlxBasic)
	{
		insert(members.indexOf(dadGroup), obj);
	}

	public function clearNotesBefore(time:Float)
	{
		// ===== v258：hcc 表驱动模式 =====
		// 这份谱面没有 anon 树，音符靠 ChartCache.cursor 现场生成，unspawnNotes 只是个中转队列。
		// 所以「清掉 time 之前的音符」不能靠遍历对象，而是把表游标二分推到 time 之后，
		// 再把已经物化出来的对象全部作废（它们的位置/相位都属于旧时间轴）。
		if (ChartCache.active)
		{
			var idx:Int = ChartCache.upperBoundTime(time);
			if (idx < 0) idx = 0;
			if (idx > ChartCache.total) idx = ChartCache.total;
			ChartCache.cursor = idx;
			// 超级性能模式的结算游标也要一起推，否则下一帧会把这段全记成 miss
			if (spSettlePtr < idx)
			{
				spSettlePtr = idx;
				// v310：假物量的侧内计数要跟着对齐，否则倍率求和的段位会错开
				if (NoteMultiplier.ready)
				{
					var mustN:Int = ChartCache.countMust(0, spSettlePtr);
					var trapN:Int = oppChartPlay ? 0 : ChartCache.countTrapMust(0, spSettlePtr);
					spLocalP = mustN - trapN;
					spLocalO = spSettlePtr - mustN;
				}
				// v310：普通模式的倍率分配游标也要跟着推，否则跳转后每颗的倍率会错位
				NoteMultiplier.resyncRuntime(spSettlePtr);
			}

			var j:Int = notes.length - 1;
			while (j >= 0)
			{
				var dn:Note = notes.members[j];
				dn.active = false;
				dn.visible = false;
				dn.ignoreNote = true;
				invalidateNote(dn);
				--j;
			}

			var k:Int = unspawnNotes.length - 1;
			while (k >= 0)
			{
				var un:Note = unspawnNotes[k];
				un.active = false;
				un.visible = false;
				un.ignoreNote = true;
				un.kill();
				un.destroy();
				unspawnNotes.remove(un);
				--k;
			}

			resetHoldInputs();
			return;
		}

		var i:Int = unspawnNotes.length - 1;
		while (i >= 0) {
			var daNote:Note = unspawnNotes[i];
			if(daNote.strumTime - 350 < time)
			{
				daNote.active = false;
				daNote.visible = false;
				daNote.ignoreNote = true;

				daNote.kill();
				unspawnNotes.remove(daNote);
				daNote.destroy();
			}
			--i;
		}

		i = notes.length - 1;
		while (i >= 0) {
			var daNote:Note = notes.members[i];
			if(daNote.strumTime - 350 < time)
			{
				daNote.active = false;
				daNote.visible = false;
				daNote.ignoreNote = true;
				invalidateNote(daNote);
			}
			--i;
		}
	}

	// fun fact: Dynamic Functions can be overriden by just doing this
	// `updateScore = function(miss:Bool = false) { ... }
	// its like if it was a variable but its just a function!
	// cool right? -Crow
	public function buildHudText():String
	{
		// 统一走原生 HUD 的同一串（hudLastTxt 由 updateNativeHUD 维护）
		if (hudLastTxt.length > 0) return hudLastTxt;
		return 'Score: ' + fmtBig(songScore) + Lang.hud('combo_cur') + combo;
	}

	// ===== Native HUD =====
	private function createNativeHUD():Void
	{
		var labels:Array<String> = [Lang.hud('hits'), Lang.hud('combo'), Lang.hud('perfect'), Lang.hud('sick'), Lang.hud('good'), Lang.hud('bad'), Lang.hud('shit'), Lang.hud('miss'), Lang.hud('nps'), '', Lang.hud('opp_hits'), Lang.hud('opp_nps')];
		hudTexts = [];
		for (i in 0...labels.length)
		{
			var t = new FlxText(30, 200 + (i * 22), 0, labels[i], 18);
			t.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			t.scrollFactor.set();
			t.borderSize = 1.25;
			// 详细结果显示：默认关闭；关闭时左侧整列（Hits/Combo/判定明细/NPS）都不显示
			t.visible = !ClientPrefs.data.hideHud && ClientPrefs.data.showDetailHud;
			uiGroup.add(t);
			hudTexts.push(t);
		}

		// v307：假物量优先 —— 只要预演成功就贴上去，不再要求 ChartCache.active
		// （普通谱面的分母来自预演，generateSong 累加过的真实值要被覆盖掉）
		if (NoteMultiplier.ready)
		{
			// v263：假物量 —— 开局直接就是预演出来的放大后总数，不再逐颗扫描（所以也没有中途跳数）
			notesPlayerTotal = NoteMultiplier.fakePlayer;
			notesOppTotal = NoteMultiplier.fakeOpp;
			hudCounted = true;
			hudCountPtr = ChartCache.total;
		}
		else if (ChartCache.active && ChartCache.total > 0)
		{
			hudCounted = false;
			hudCountPtr = 0;
			notesPlayerTotal = 0;   // v193：generateSong 已经累加过一次，这里不清零会和 packs 统计叠加成双倍
			notesOppTotal = 0;
		}
		else hudCounted = true;

		createV243Panel();
	}

	/** v243：血条正上方统计面板。四行 FlxText（前三行 NPS 一个开关，第四行 Rendered/Skipped 一个开关）。
	 *  位置：整块底边贴 healthBar.y 上沿（healthBar 上滚 0.89H、下滚 0.11H，自动跟随）。 */
	private function createV243Panel():Void
	{
		v243Texts = [];
		v243Last = ['', '', '', ''];
		var fN:Int = 28;
		var fS:Int = 28; // v245：第四行字体与前三行一致（20 → 28）
		var lhN:Int = 32;
		var lhS:Int = 32;
		var top:Float = healthBar.y - 30 - (lhN * 3 + lhS); // v245：整块上移 20px（离血条间隙 10 → 30）
		// v296：开着下落式时血条贴屏幕顶部（0.11H），整块排到它上方就出屏了（top 是负数）。
		// 下滚把这块挂到分数统计行（scoreTxt）下面，四行照着往下排；上滚保持原位不动。
		if (ClientPrefs.data.downScroll)
		{
			if (scoreTxt != null) top = scoreTxt.y + 30; // scoreTxt 20 号字，行高约 24，留 6px 间隙
			else top = healthBar.y + 40;
		}
		var ys:Array<Float> = [top, top + lhN, top + lhN * 2, top + lhN * 3];
		var fsz:Array<Int> = [fN, fN, fN, fS];
		for (i in 0...4)
		{
			var t = new FlxText(0, ys[i], FlxG.width, '', fsz[i]);
			t.setFormat(Paths.font("vcr.ttf"), fsz[i], FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			t.scrollFactor.set();
			t.borderSize = 1.25;
			t.visible = false;
			uiGroup.add(t);
			v243Texts.push(t);
		}
	}

	private function spCountRenderedNotes():Int
	{
		if (notes == null) return 0;
		var n:Int = 0;
		var mem = notes.members;
		var len:Int = notes.length;
		var i:Int = 0;
		while (i < len)
		{
			var nt:Note = mem[i];
			if (nt != null && nt.exists && nt.alive && nt.visible) n++;
			i++;
		}
		return n;
	}

	private function updateV243Panel():Void
	{
		if (v243Texts.length < 4) return;
		var hide:Bool = ClientPrefs.data.hideHud;
		var npsOn:Bool = ClientPrefs.data.showNpsPanel && !hide;
		var renOn:Bool = ClientPrefs.data.showRenderStats && !hide;
		v243Texts[0].visible = npsOn;
		v243Texts[1].visible = npsOn;
		v243Texts[2].visible = npsOn;
		v243Texts[3].visible = renOn;
		if (npsOn)
		{
			var a:Int = Std.int(spOppNpsCur);
			var am:Int = Std.int(spOppNpsMaxF);
			var b:Int = Std.int(spNpsCur);
			var bm:Int = Std.int(spNpsMaxF);
			var c:Int = a + b;
			var cm:Int = Std.int(v243SumMax);
			var s0:String = a + '/' + am;
			var s1:String = b + '/' + bm;
			var s2:String = c + '/' + cm;
			if (v243Last[0] != s0) { v243Last[0] = s0; v243Texts[0].text = s0; }
			if (v243Last[1] != s1) { v243Last[1] = s1; v243Texts[1].text = s1; }
			if (v243Last[2] != s2) { v243Last[2] = s2; v243Texts[2].text = s2; }
		}
		if (renOn)
		{
			v243Rendered = spCountRenderedNotes();
			if (v243Rendered > v243MaxRendered) v243MaxRendered = v243Rendered;
			v243Skipped = v243SkipFrame;
			if (v243Skipped > v243MaxSkipped) v243MaxSkipped = v243Skipped;
			var s3:String = Lang.hud('render_skip') + v243Rendered + '/' + v243Skipped + '/' + v243MaxRendered + '/' + v243MaxSkipped;
			if (v243Last[3] != s3) { v243Last[3] = s3; v243Texts[3].text = s3; }
		}
	}

	/** v242：谱面 NPS —— 完整按 Threadripper 的写法（Playfield.stats）：
	 *     chartNPS = passed(t) − passed(t − 1000)
	 *  passed 走 ChartCache.passed（TE 的 NoteStore.passed 的等价实现），数的是谱面
	 *  时间轴上过线的音符头（长条算 1 颗、叠放按原颗数），和命中/抽样/帧内生成量无关。
	 *  v212 的对手谱面换边保留：开 oppChartPlay 时玩家在打的那侧 = chart 的对手侧。 */
	private function spChartNps(t:Float, player:Bool):Float
	{
		var wantMust:Bool = oppChartPlay ? !player : player;
		var cur:Float = ChartCache.passed(t, wantMust);
		var prev:Float = ChartCache.passed(t - 1000.0, wantMust);
		var v:Float = cur - prev;
		return v < 0 ? 0.0 : v;
	}

	/** v191：原版 0.7.3 的评级名。直接复用 static ratingStuff 表，语义与 upstream 完全一致：
	 *  严格小于判定（20.0% 已是 Shit，19.9% 还是 You Suck!），最后一项 Perfect!! 不参与循环，
	 *  只有 100% 才会出现；Nice 因为阈值 0.69 / 下一项 0.7，只占 69%~69.9% 这一个窄区间。
	 *  p 传 0~1 的百分比。Lua 改 ratingStuff 这里会跟着变。 */
	public static function ratingNameByPercent(p:Float):String
	{
		p = Math.min(1, Math.max(0, p));
		var name:String = ratingStuff[ratingStuff.length - 1][0];
		if (p < 1)
			for (i in 0...ratingStuff.length - 1)
				if (p < ratingStuff[i][1])
				{
					name = ratingStuff[i][0];
					break;
				}
		return name;
	}

	private function updateNativeHUD():Void
	{
		// 详细结果显示（Visuals and UI）：关掉时既不显示左侧整列，也不做逐颗物量统计，省掉每帧 5 万次扫描。
		var sideOn:Bool = ClientPrefs.data.showDetailHud && !ClientPrefs.data.hideHud;

		// --- 物量统计：缓存态分帧扫 packs，每帧扫多少由「物量统计速度」设置（5万 - 5亿）---
		if (!hudCounted && ChartCache.active && ChartCache.packs == null)
		{
			// v7 分块：常驻表被放掉了（packs == null），不能再逐颗扫，否则空指针。
			// 这里直接放弃「我方/对手分别计数」，只显示总物量。
			hudCounted = true;
			// v201：分块态没有 mustPress 表，只能按两侧各半估；开启对手谱面时对手侧不显示
			var half:Int = Std.int(ChartCache.total * 0.5);
			notesPlayerTotal = half;
			// v212：非游玩方也要有分母，HUD 才不会显示 0
			notesOppTotal = ChartCache.total - half;
		}
		if (!hudCounted && sideOn && ChartCache.active && ChartCache.packs != null)
		{
			var total:Int = ChartCache.total;
			var batch:Int = Std.int(ClientPrefs.data.hudCountBatch);
			if (batch < 50000) batch = 50000;
			else if (batch > 500000000) batch = 500000000;
			var end:Int = hudCountPtr + batch;
			if (end > total) end = total;
			var i:Int = hudCountPtr;
			while (i < end)
			{
				var p:Int = ChartCache.packs[i];
				// v212：两侧都要计数，开对手谱面时只是把「哪一侧算玩家」换边
				var mustSide:Bool = (p & (1 << 13)) != 0;
				if (mustSide != oppChartPlay)
				{
					if (!ChartCache.isPlayerTrapPack(p)) notesPlayerTotal++;   // v308：我方陷阱箭头不计入分母
				}
				else notesOppTotal++;
				i++;
			}
			hudCountPtr = end;
			if (end >= total) hudCounted = true;
		}

		// --- NPS：v242 完整移植 Threadripper 的算法（Playfield.stats + NoteStore.passed）---
		//    TE 是每帧无条件算（不跟显示开关走）：
		//        chartNotesPassed    = passed(t, PLAYER)
		//        oppChartNotesPassed = passed(t, OPP)
		//        chartNPS    = chartNotesPassed    - passed(t - 1000, PLAYER)
		//        oppChartNPS = oppChartNotesPassed - passed(t - 1000, OPP)
		//        chartMaxNPS / oppChartMaxNPS = 每帧读数的历史最大
		//    并全部 setOnScripts 暴露给 Lua/Hscript（变量名与 TE 一致）；HUD 显示向下取整。
		var spT:Float = Conductor.songPosition;
		// v249：谱面时间轴 NPS（TE 的 passed(t)-passed(t-1000)）可用性
		var spChartOk:Bool = (ChartCache.hasTable() && ChartCache.hasCk()) || ChartCache.isChunked();
		// v248/v249：
		//  - 普通模式手打（非 botplay、非超级性能缓存）：只有「我方」NPS 用实际命中桶统计（不按键不涨）；
		//  - 对手 NPS 始终用 TE 谱面时间轴算法（有表就可用）；
		//  - 普通 botplay 与超级性能模式：两侧都照旧用 TE（有表时）。
		var spSuperChart:Bool = ClientPrefs.data.superPerf && ChartCache.active;
		var spHandNormal:Bool = !cpuControlled && !spSuperChart;
		var spUseChartP:Bool = spChartOk && !spHandNormal;
		var spUseChartO:Bool = spChartOk;

		// 命中桶（每 100ms 一格，10 格 = 最近 1 秒），始终维护，供我方手打 / 无表兜底使用
		var idx:Int = Std.int(Conductor.songPosition / 100) % 10;
		if (idx != hudBucketIdx)
		{
			hudBuckets[idx] = 0;
			hudOppBuckets[idx] = 0;
			hudBucketIdx = idx;
		}
		var dH:Int = songHits - hudLastHits;
		hudLastHits = songHits;
		var dO:Int = oppHits - hudLastOpp;
		hudLastOpp = oppHits;
		if (dH > 0) hudBuckets[idx] += dH;
		if (dO > 0) hudOppBuckets[idx] += dO;
		var sum:Int = 0;
		var sumO:Int = 0;
		for (i in 0...10)
		{
			sum += hudBuckets[i];
			sumO += hudOppBuckets[i];
		}

		var chartP:Float = 0;
		var chartO:Float = 0;
		if (spUseChartP) chartP = spChartNps(spT, true);
		if (spUseChartO) chartO = spChartNps(spT, false);

		spNpsCur = spUseChartP ? chartP : sum;
		spOppNpsCur = spUseChartO ? chartO : sumO;
		// v250：普通模式手打我方的精准 NPS：每帧一次，遍历列表删掉过期项（项目 < 歌曲时间），
		// 列表项目数 = 当前 NPS。
		if (spHandNormal)
		{
			var nowT:Float = spT;
			if (nowT < v250LastT - 50) v250HitExpire = []; // 时间回拨（重开/练习跳转）清空
			v250LastT = nowT;
			var keep:Int = 0;
			var totalL:Int = v250HitExpire.length;
			var li:Int = 0;
			while (li < totalL)
			{
				if (v250HitExpire[li] >= nowT)
				{
					v250HitExpire[keep] = v250HitExpire[li];
					keep++;
				}
				li++;
			}
			while (v250HitExpire.length > keep) v250HitExpire.pop();
			spNpsCur = v250HitExpire.length;
		}
		if (spNpsCur > spNpsMaxF) spNpsMaxF = spNpsCur;
		if (spOppNpsCur > spOppNpsMaxF) spOppNpsMaxF = spOppNpsCur;
		hudNps = Std.int(spNpsCur);
		hudOppNps = Std.int(spOppNpsCur);
		if (hudNps > hudNpsMax) hudNpsMax = hudNps;
		if (hudOppNps > hudOppNpsMax) hudOppNpsMax = hudOppNps;

		// 过线颗数 + 暴露脚本变量（与 TE 同名）
		var spPassedP:Float = 0;
		var spPassedO:Float = 0;
		if (spChartOk)
		{
			var spWantMustP:Bool = !oppChartPlay;
			spPassedP = ChartCache.passed(spT, spWantMustP);
			spPassedO = ChartCache.passed(spT, !spWantMustP);
		}
		var spSumNow:Float = spNpsCur + spOppNpsCur;
		if (spSumNow > v243SumMax) v243SumMax = spSumNow;
		updateV243Panel();
		setOnScripts('chartNotesPassed', spPassedP);
		setOnScripts('oppChartNotesPassed', spPassedO);
		setOnScripts('chartNPS', spNpsCur);
		setOnScripts('oppChartNPS', spOppNpsCur);
		setOnScripts('chartMaxNPS', spNpsMaxF);
		setOnScripts('oppChartMaxNPS', spOppNpsMaxF);
		// v263：假物量模式下，Lua/Hscript 拿到的总物量也是放大后的（开局即终值）
		var v263DispTotal:Int = NoteMultiplier.ready ? NoteMultiplier.fakeTotal : ChartCache.total;
		setOnScripts('chartNotesLoaded', v263DispTotal);
		setOnScripts('chartNoteCount', v263DispTotal);
		setOnScripts('chartTotalNotes', notesPlayerTotal);
		setOnScripts('oppChartTotalNotes', notesOppTotal);
		// v307：假物量三套数（我方 / 对方 / 全部），做 HUD 或脚本外部显示用
		setOnScripts('fakeNotesPlayer', NoteMultiplier.ready ? NoteMultiplier.fakePlayer : 0);
		setOnScripts('fakeNotesOpponent', NoteMultiplier.ready ? NoteMultiplier.fakeOpp : 0);
		setOnScripts('fakeNotesTotal', NoteMultiplier.ready ? NoteMultiplier.fakeTotal : 0);
		setOnScripts('fakeNotesReady', NoteMultiplier.ready);
		setOnScripts('keyCount', MultiK.laneCount());
		if (combo > maxComboSeen) maxComboSeen = combo;

		if (hudTexts.length < 12) return;

		var sicks:Int = ratingsData[1].hits;
		var goods:Int = ratingsData[2].hits;
		var bads:Int = ratingsData[3].hits;
		var shits:Int = ratingsData[4].hits;

		// 左侧明细整列：关掉时完全不拼字符串、不写文本，只剩底部那一行
		if (sideOn)
		{
		if (hudCounted)
		{
			// v252：手打显示自己数的「击中的Note」（不受练习模式 / 评级关闭影响）；bot 仍显示成绩口径
			var hitShown:Int = cpuControlled ? songHits : (v252Hits > songHits ? v252Hits : songHits);
			var denom:Int = notesPlayerTotal;
			if (denom <= 0) denom = ChartCache.total > 0 ? ChartCache.total : (songNotes > 0 ? songNotes : 0);
			var pct:Float = denom > 0 ? (hitShown / denom) * 100 : 0;
			var opct:Float = notesOppTotal > 0 ? (oppHits / notesOppTotal) * 100 : 0;
			setHudLine(0, Lang.hud('hits') + hitShown + '/' + denom + ' (' + fmtPct(pct) + '%)');
			setHudLine(10, Lang.hud('opp_hits') + oppHits + '/' + notesOppTotal + ' (' + fmtPct(opct) + '%)');
		}
		else
		{
			var prog:Int = ChartCache.total > 0 ? Std.int(hudCountPtr / ChartCache.total * 100) : 0;
			setHudLine(0, Lang.hud('hits') + (cpuControlled ? songHits : (v252Hits > songHits ? v252Hits : songHits)) + Lang.hud('counting') + prog + '%');
			setHudLine(10, Lang.hud('opp_hits') + oppHits + Lang.hud('counting') + prog + '%');
		}
		setHudLine(1, Lang.hud('combo') + maxComboSeen);
		setHudLine(2, Lang.hud('perfect') + (cpuControlled ? combo : perfects));
		setHudLine(3, Lang.hud('sick') + sicks);
		setHudLine(4, Lang.hud('good') + goods);
		setHudLine(5, Lang.hud('bad') + bads);
		setHudLine(6, Lang.hud('shit') + shits);
		setHudLine(7, Lang.hud('miss') + songMisses);
		if (ClientPrefs.data.showNps)
		{
			setHudLine(8, Lang.hud('nps') + hudNps + '/' + hudNpsMax);
			setHudLine(11, Lang.hud('opp_nps') + hudOppNps + '/' + hudOppNpsMax);
		}
		else
		{
			setHudLine(8, '');
			setHudLine(11, '');
		}
		setHudLine(9, '');
		}

		var npsSeg:String = ClientPrefs.data.showNps ? (Lang.hud('nps_seg') + hudNps + '/' + hudNpsMax) : '';
		var txt:String;
		if (cpuControlled)
		{
			txt = Lang.hud('score') + fmtBig(songScore)
				+ Lang.hud('combo_cur') + combo
				+ npsSeg
				+ Lang.hud('notes') + oppHits + ' + ' + songHits + ' = ' + (songHits + oppHits);
		}
		else
		{
			var judged:Int = sicks + goods + bads + shits + perfects + songMisses;
			var acc:Float = -1;
			if (judged > 0)
				acc = (((sicks + perfects) * 100) + (goods * 70) + (bads * 40)) / (judged * 100) * 100;
			var ratingTxt:String = '?';
			if (acc >= 0)
			{
				// v191：评级名改回原版 0.7.3 ratingStuff 那套词（You Suck! / Shit / Bad / Bruh / Meh / Nice / Good / Great / Sick! / Perfect!!）
				var ratingName:String = ratingNameByPercent(acc / 100);
				var fc:String = Lang.hud('clear');
				if (songMisses == 0 && bads == 0 && shits == 0 && goods == 0 && sicks == 0) fc = 'PP';
				else if (songMisses == 0 && bads == 0 && shits == 0 && goods == 0) fc = 'SFC';
				else if (songMisses == 0 && bads == 0 && shits == 0) fc = 'GFC';
				else if (songMisses == 0) fc = 'FC';
				else if (songMisses <= 10) fc = 'SDCB';
				ratingTxt = ratingName + ' (' + fmtPct(acc) + '%) - ' + fc;
			}
			// v305：手打（非 botplay）底栏把 Misses 提到 Combo 前面 —— 只动这一行，左侧详细栏不动
			txt = Lang.hud('score') + fmtBig(songScore)
				+ Lang.hud('miss_cur') + songMisses
				+ Lang.hud('combo_cur') + combo
				+ npsSeg
				+ Lang.hud('rating') + ratingTxt;
		}

		// v313：底栏的 [Fake] / [WR] 标记全部去掉（用户要求，占分数位置看着乱）。
		// 以后要显示 WR 状态，建议加在下面这些位置（不要再塞进 scoreTxt）：
		//   1) 左侧详细栏（showDetailHud 打开时）顶端单独一行小字 'WR'；
		//   2) 选歌界面歌曲信息/难度条旁边；
		//   3) 结算界面标题旁。
		// 现在底栏保持原版样子。

		if (txt != hudLastTxt)
		{
			hudLastTxt = txt;
			scoreTxt.text = txt;
		}

		// --- 内存峰值（Visuals and UI）：已由 FPSCounter 常驻采样，这里不再推值（v186） ---
	}

	// ===== 超级性能模式：数据层批量结算 =====
	// 一颗真 Note 都不判，直接按时间轴把 [上一帧, 本帧] 内到点的音符整批记账。
	// 密集段（未来 1 秒内 > SP_DENSE_NPS 颗）不物化任何箭头，只用 96 个假 Note 摆样子。
	private function spUpperBound(tEnd:Float):Int
	{
		return spUpperBoundFrom(spSettlePtr, tEnd);
	}

	/** 从 from 开始二分查找「最后一个 <= tEnd 的下标 + 1」：极密集段直接跳游标，避免线性扫百万次 */
	private function spUpperBoundFrom(from:Int, tEnd:Float):Int
	{
		var lo:Int = from;
		var hi:Int = ChartCache.total - 1;
		var res:Int = ChartCache.total;
		while (lo <= hi)
		{
			var mid:Int = (lo + hi) >> 1;
			if (ChartCache.times[mid] <= tEnd) lo = mid + 1;
			else
			{
				res = mid;
				hi = mid - 1;
			}
		}
		return res;
	}

	/**
	 * 超级性能模式的箭头打击特效。
	 * 做法完全照搬「对手侧」原本的表现：过判定线就闪一下 confirm，绝不切 pressed。
	 * - 每帧每侧每轨最多 1 次 playAnim（同一轨已经在 confirm 就跳过，等它播完再闪）
	 * - 超过 SP_FX_HOLD 没命中还卡在 confirm/pressed 的轨，兜底回 static
	 * - 因此高 NPS 下是「持续闪」，不会出现「键被按住不放」的贴图
	 */
	private function spStrumFx():Void
	{
		var mp:Int = spFxMaskP;
		var mo:Int = spFxMaskO;

		spStrumSide(playerStrums, mp, 0);
		spStrumSide(opponentStrums, mo, MultiK.laneCount());
	}

	private function spStrumSide(group:FlxTypedGroup<StrumNote>, mask:Int, base:Int):Void
	{
		if (group == null) return;
		var n:Int = group.length;
		if (n > 4) n = 4;
		var el:Float = FlxG.elapsed;
		for (i in 0...n)
		{
			var spr:StrumNote = group.members[i];
			if (spr == null) continue;
			var idx:Int = base + i;
			var hit:Bool = (mask & (1 << i)) != 0;
			if (hit) spLaneAge[idx] = 0;
			else spLaneAge[idx] += el;

			var cur:String = spr.animation.curAnim != null ? spr.animation.curAnim.name : '';
			// v240/v241：长条正按着这条轨 —— 保持 confirm（force=false，不重播帧），并且不回 static
			// 截止时间由 ChartCache 的 susLen 直接算出（见 spScanSettleLanes），关掉更好的箭头吞食也有效
			if (spHoldEnd[idx] > Conductor.songPosition)
			{
				spr.playAnim('confirm', false);
				spr.resetAnim = 0.06;
				spLaneAge[idx] = 0;
				continue;
			}
			if (hit)
			{
				if (true) // 原版：每次命中都重播 confirm；本函数每帧只跑一次，NPS>FPS 时自然饱和在 FPS
				{
					spr.playAnim('confirm', false);
					spr.resetAnim = ART_CONFIRM_SEC / playbackRate;
				}
			}
			else if (spLaneAge[idx] >= SP_FX_HOLD && (cur == 'confirm' || cur == 'pressed'))
			{
				spr.playAnim('static', false);
				spr.resetAnim = 0;
			}
		}
	}

	// v241：超级性能模式的长按保持 —— 每轨「按到什么时候」（Conductor.songPosition 绝对时间，毫秒）
	// 0..3 我方，4..7 对手。数据来自 ChartCache（packs + susLens），不再依赖可见 Note：
	// 关掉「更好的箭头吞食」走抽样丢音符时，按钮特效和角色长按唱歌照样生效。
	// 同时供 spStrumSide（按钮特效）与 spCharSing（按住唱歌）使用。
	private var spHoldEnd:Array<Float> = [for (i in 0...64) 0.0];
	private var spHoldLastT:Float = 0;

	// v204：本帧结算区间扫出来的 lane 掩码（箭头特效 / 角色动作 / 喷溅共用，只扫一次）
	private var spScanP:Int = 0;
	private var spScanO:Int = 0;

	/**
	 * v204：把「本帧刚刚结算过」的那段下标扫成 lane 位。
	 * 批量记账只有计数、没有 lane，所以这里按区间扫一遍 packs：
	 * 每侧只需要知道「这一帧哪些轨有音符」，两边四轨都亮齐就提前跳出，平均只扫很少几十颗。
	 * 关键点：它不依赖 Note 对象 —— 跳读抽样把某些音符整个省掉时，
	 * 箭头特效和角色动作依然能按这份掩码正确触发（喷溅也是同一份）。
	 */
	private function spScanSettleLanes(from:Int, to:Int):Void
	{
		spScanP = 0;
		spScanO = 0;
		// v340：只有「列数 ≠ 4」时 2bit lane 才对不上；4 列时即使开着多 K 也必须照扫，
		// 否则 spHoldEnd 全是 0 → 超性下长条喷溅一条都起不来（v319 那刀砍太狠）。
		if (MultiK.on() && MultiK.laneCount() != 4) return;
		if (ChartCache.packs == null) return;
		if (from < 0) from = 0;
		var total:Int = ChartCache.total;
		if (to > total) to = total;
		var i:Int = from;
		while (i < to)
		{
			var p:Int = ChartCache.packs[i];
			var lane:Int = p & 3;
			var selfSide:Bool = (p & (1 << 13)) != 0;
			if (selfSide) spScanP |= 1 << lane;
			else spScanO |= 1 << lane;
			// v241：长条头（susLens > 0）→ 记下这条轨「要按住到 susLen 结束」的截止时间。
			// 只看 packs，不看 Note —— 抽样把长条 Note 丢掉时也能正确按住（修「关掉更好的
			// 箭头吞食后长按按钮特效不生效」）。去掉原来的提前 return，保证整段区间都扫到长条。
			var sl:Int = ChartCache.susLens[i];
			if (sl > 0)
			{
				var hIdx:Int = (selfSide ? 0 : MultiK.laneCount()) + lane;
				var secIdx:Int = (p >> 15) & 1023;
				var hEnd:Float = ChartCache.times[i] + sl + ChartCache.stepFor(secIdx);
				if (hEnd > spHoldEnd[hIdx]) spHoldEnd[hIdx] = hEnd;
			}
			i++;
		}
	}

	/** v204：用 spScanP/O 生成喷溅 —— 每侧每轨每帧最多一个（NPS>FPS 时饱和在帧率，低于帧率时一颗不漏） */
	private function spSplashEmit():Void
	{
		if (playerStrums == null || opponentStrums == null) return;
		var mp:Int = spScanP;
		var mo:Int = spScanO;
		if (mp == 0 && mo == 0) return;

		// 长时间高速跑时回收最老的喷溅，避免 group 无限变长
		while (grpNoteSplashes.length > 160)
		{
			var old:NoteSplash = grpNoteSplashes.members[0];
			if (old == null) break;
			grpNoteSplashes.remove(old, true);
			old.kill();
		}

		for (l in 0...4)
		{
			if ((mp & (1 << l)) != 0)
			{
				var sp:StrumNote = playerStrums.members[l];
				if (sp != null) spawnNoteSplash(sp.x, sp.y, l, null);
			}
			if ((mo & (1 << l)) != 0)
			{
				var so:StrumNote = opponentStrums.members[l];
				if (so != null) spawnNoteSplash(so.x, so.y, l, null);
			}
		}
	}

	/**
	 * 超级性能模式下的角色唱歌动画（按命中 lane 驱动，每帧最多切一次）。
	 * - 数据来源就是 note 循环里已经记好的位掩码，零额外遍历
	 * - 频率上限 = 帧率：一帧里无论多少条 lane 命中，每侧只切一次，
	 *   所以切换次数永远不会超过 NPS 上限（NPS > FPS 时饱和在 FPS）
	 * - 同一条轨连续命中：等当前 sing 播完再重播，不会每帧从第 0 帧重启
	 * - 我方靠 playerDance() 回 idle；对手由 Character.update 自己 holdTimer 到期回 idle
	 */
	private function spCharSing():Void
	{
		spFrameId++;
		if (boyfriend != null && spFxMaskP != 0 && spSingFrameP != spFrameId)
		{
			var ln:Int = spPickLane(spFxMaskP, spSingLaneP);
			if (ln >= 0)
			{
				spSingLaneP = ln;
				spSingFrameP = spFrameId;
				spSingOne(boyfriend, ln);
			}
		}
		if (dad != null && spFxMaskO != 0 && spSingFrameO != spFrameId)
		{
			var ln2:Int = spPickLane(spFxMaskO, spSingLaneO);
			if (ln2 >= 0)
			{
				spSingLaneO = ln2;
				spSingFrameO = spFrameId;
				spSingOne(dad, ln2);
			}
		}
		// v241：长条按住期间保持唱歌（对齐普通模式 botplay ── 长条段只续 holdTimer，不重播动画）。
		// 超性能模式的 packs 只有长条「头」一条，按住区间靠 spHoldEnd 的截止时间撑住；
		// 所以长条不会再是「按一下普通键」的观感，而是整段都停在 sing 上，松手（到期）才回 idle。
		var spNow:Float = Conductor.songPosition;
		if (boyfriend != null)
		{
			var holdP:Int = -1;
			var bestP:Float = 0;
			for (l in 0...MultiK.laneCount())
				if (spHoldEnd[l] > spNow && spHoldEnd[l] > bestP) { bestP = spHoldEnd[l]; holdP = l; }
			if (holdP >= 0)
			{
				if (spSingFrameP == spFrameId) boyfriend.holdTimer = 0;
				else spHoldSing(boyfriend, holdP);
			}
		}
		if (dad != null)
		{
			var holdO:Int = -1;
			var bestO:Float = 0;
			var ldN:Int = MultiK.laneCount();
			for (l in 0...ldN)
				if (spHoldEnd[ldN + l] > spNow && spHoldEnd[ldN + l] > bestO) { bestO = spHoldEnd[ldN + l]; holdO = l; }
			if (holdO >= 0)
			{
				if (spSingFrameO == spFrameId) dad.holdTimer = 0;
				else spHoldSing(dad, holdO);
			}
		}

		// 我方 sing 超时回 idle（与普通模式的 playerDance 等价）
		if (boyfriend != null) playerDance();

		// v188：对手也兜一层。Character.update 里的 holdTimer 判定照常生效，
		// 但班次里若这一帧没有走过 notes 遍历（稀疏段），update 与这次调用之间的时序会差一截，
		// 这里显式按同一个阈值回落，保证两侧都不会停在 sing 上。
		if (dad != null && dad.holdTimer >= Conductor.stepCrochet * (0.0011 #if FLX_PITCH / (FlxG.sound.music != null ? FlxG.sound.music.pitch : 1) #end) * dad.singDuration)
		{
			var dadAnim:String = dad.getAnimationName();
			if (dadAnim.startsWith('sing') && !dadAnim.endsWith('miss'))
				dad.dance();
			dad.holdTimer = 0;
		}
	}

	/**
	 * 从掩码里挑一条 lane：优先挑和上次不同的（动作有变化），
	 * 但如果这一帧只有「上次那条」在响，就返回它自己 ——
	 * 否则单轨集中的段落会一次都不再播（旧版的 bug）。
	 */
	private function spPickLane(mask:Int, last:Int):Int
	{
		for (i in 1...5)
		{
			var l:Int = i & 3;
			if (l != last && (mask & (1 << l)) != 0) return l;
		}
		if (last >= 0 && (mask & (1 << last)) != 0) return last;
		for (i in 0...4)
			if ((mask & (1 << i)) != 0) return i;
		return -1;
	}

	/**
	 * 给单个角色播一次 sing。
	 * - 换轨：立刻 force 重播，动作跟着轨道走
	 * - 同轨：如果这套动作还没播完，就什么都不做（不打断、也不重置）
	 *   播完了才从头再来一次 —— 单轨密集段看起来就是「一直在唱」，
	 *   而不是每帧把帧索引按回 0（那样只会定格在起手姿势）
	 */
	/**
	 * v241：长条按住中的角色保持 —— 只续 holdTimer（不重播动画，对齐普通模式 botplay）。
	 * 如果角色当前已经不在唱（被别的动作顶掉 / 已回落），就把这条轨的 sing 接回来。
	 */
	private function spHoldSing(char:Character, lane:Int):Void
	{
		if (char == null) return;
		var cur:String = char.getAnimationName();
		if (!cur.startsWith('sing'))
			char.playAnim('sing' + SP_LANE_NAMES[lane % 4], true);
		char.holdTimer = 0;
	}

	private function spSingOne(char:Character, lane:Int):Void
	{
		if (char == null) return;
		var nm:String = 'sing' + SP_LANE_NAMES[lane % 4];
		// 原版行为：每次命中都重播；NPS>FPS 时整帧只汇总播一次，等价 NPS=FPS
		char.playAnim(nm, true);
		char.holdTimer = 0;
	}

	/** v308：这颗音符算不算「我方陷阱箭头」——开关开着 + 玩家侧(mustPress 已按 oppChartPlay 换过边) + noteType 在 trapNotes 清单里 */
	private inline function isTrapPlayerNote(n:Note):Bool
	{
		return ClientPrefs.data.skipTrapNotes && n.mustPress && ChartCache.isTrapName(n.noteType);
	}

	private function superBulkScore(k:Int, ko:Int, kMul:Int = -1, koMul:Int = -1):Void
	{
		// v310：假物量 —— 账按倍率放大（kMul/koMul），连击仍按颗数（k/ko）
		if (koMul < 0) koMul = ko;
		if (kMul < 0) kMul = k;
		if (ko > 0) oppHits += koMul;
		if (k < 1)
		{
			hudDirty = true;
			return;
		}
		songNotes += kMul;
		songHits += kMul;
		totalPlayed += kMul;
		perfects += kMul;
		if (ratingsData.length > 0) ratingsData[0].hits += kMul;
		songScore += k * 500.0;
		combo += k;
		if (combo > maxComboSeen) maxComboSeen = combo;
		hudDirty = true;
	}

	private function spInitFakeNotes():Void
	{
		spInited = true;
		spFakeGroup = new FlxTypedGroup<Note>();
		spFakeGroup.cameras = [camHUD];
		noteGroup.add(spFakeGroup);
	}

	private function spFakeAt(i:Int):Note
	{
		while (spFakeNotes.length <= i)
		{
			var nn:Note = new Note(0, spFakeNotes.length & 3, null);
			nn.mustPress = true;
			nn.ignoreNote = true;
			nn.visible = false;
			nn.scrollFactor.set();
			spFakeGroup.add(nn);
			spFakeNotes.push(nn);
		}
		return spFakeNotes[i];
	}

	private function superUpdateFakeNotes(t:Float):Void
	{
		if (!spInited) spInitFakeNotes();
		if (!ChartCache.hasTable())
		{
			for (i in 0...SP_FAKE_COUNT) spFakeAt(i).visible = false;
			return;
		}
		var show:Bool = spDense && ClientPrefs.data.showNotes;
		var span:Int = spAheadEnd - spSettlePtr;
		var fakeCrochet:Float = (60 / SONG.bpm) * 1000;
		var spd:Float = songSpeed / playbackRate;
		for (i in 0...SP_FAKE_COUNT)
		{
			var n:Note = spFakeAt(i);
			if (!show || span < 1)
			{
				n.visible = false;
				continue;
			}
			if (n.strumTime <= t || n.strumTime > t + 1100)
			{
				// 在「未来 1 秒窗口」里随机取一颗：每次重生换个位置，避免 96 个槽位固定成静态阵
				var pick:Int = spSettlePtr + Std.int(Math.random() * span);
				if (pick >= spAheadEnd) pick = spAheadEnd - 1;
				var p:Int = ChartCache.packs[pick];
				n.strumTime = ChartCache.times[pick];
				n.noteData = p & 7;
				n.mustPress = (p & (1 << 13)) != 0;
				// 重生时至少留 80ms 提前量，避免刚好落在判定线上又「穿」过去
				if (n.strumTime < t + 80) n.strumTime = t + 80;
			}
			var st:StrumNote = (n.mustPress ? playerStrums : opponentStrums).members[n.noteData & 3];
			n.followStrumNote(st, fakeCrochet, spd);
			// 越过判定线就立刻收掉：每帧只多一次浮点比较（96 个假 Note ≈ 0 开销）
			// 上滚：y 越大越靠下 → y 超过判定线就收；下滚反之。
			var over:Bool = ClientPrefs.data.downScroll ? (n.y < st.y - 4) : (n.y > st.y + 4);
			if (over)
			{
				n.visible = false;
				n.strumTime = 0;   // 标记作废，下一帧重新取样
				continue;
			}
			n.visible = true;
		}
	}

	// v212：对手侧动画节流（每 lane 每帧一次），对齐我方 botplay
	private var animFrameNo:Int = 0;
	// v274：对方箭头的「我方 botplay 式」结算 —— 帧内 lane 去重位掩码
	private var oppLiteLanes:Int = 0;
	private var oppLiteFrameSeen:Int = -1;
	private var animFrameSeen:Int = -1;
	private var animLanesBusy:Int = 0;

	private function superPerfTick(spawnLimit:Float):Void
	{
		var t:Float = Conductor.songPosition;
		var settleFrom:Int = spSettlePtr;   // v199：本帧结算区间起点（超性能喷溅要按区间扫 lane）
		// v241：时间回拨（练习跳转/重开）时清掉长按截止时间，避免旧时间轴上的长条残留按住
		if (t < spHoldLastT)
		{
			for (i in 0...MultiK.laneSlots()) spHoldEnd[i] = 0;
			clearHoldSplashes();   // v277：长按喷溅跟着时间轴一起清
		}
		spHoldLastT = t;

		// 1) 批量结算：把 [上次游标, t] 内到点的音符一次记账（纯整数，无对象操作）
		//    整表(V5)模式走「前缀和 + 二分」：一帧 1.4 万次迭代 → 28 步二分 + ≤2×1024 次残余。
		//    检查点不可用（分块 V7 / 谱面未排序）时自动退回逐颗扫描，结果完全一致，绝不跳记。
		var k:Int = 0;
		var ko:Int = 0;
		if (ChartCache.hasCk())
		{
			var newPtr:Int = ChartCache.upperBoundTime(t);
			if (newPtr > spSettlePtr)
			{
				k = ChartCache.countMust(spSettlePtr, newPtr);
				ko = (newPtr - spSettlePtr) - k;
				spSettlePtr = newPtr;
			}
		}
		else
		{
			while (spSettlePtr < ChartCache.total && ChartCache.times[spSettlePtr] <= t)
			{
				if ((ChartCache.packs[spSettlePtr] & (1 << 13)) != 0) k++;
				else ko++;
				spSettlePtr++;
			}
		}
		// v262：对手这一帧有到点音符 → 等同于逐颗判定时调了一次 opponentNoteHit，
		// 打开相机回弹（否则 Add Camera Zoom 加上去的 zoom 永远回不来）
		if (ko > 0) camZooming = true;

		// v308：我方陷阱箭头不结算 —— 先从 mustPress 计数里扣掉（对手侧一律照打）
		if (!oppChartPlay && k > 0)
		{
			var kTrap:Int = ChartCache.countTrapMust(settleFrom, spSettlePtr);
			if (kTrap > 0) k -= kTrap;
		}
		// v310：假物量 —— 这段区间该记多少物量按倍率求和，不是按颗 +1
		var kMul:Int = k;
		var koMul:Int = ko;
		if (NoteMultiplier.ready)
		{
			kMul = NoteMultiplier.sumMul(!oppChartPlay, spLocalP, spLocalP + k);
			koMul = NoteMultiplier.sumMul(oppChartPlay, spLocalO, spLocalO + ko);
			spLocalP += k;
			spLocalO += ko;
		}
		// v212：开对手谱面时成绩仍只算对手物量（交换），但另一侧计数保留 —— 只进 HUD 显示，不进分数
		if (oppChartPlay) { var swapKK:Int = k; k = ko; ko = swapKK; var swapM:Int = kMul; kMul = koMul; koMul = swapM; }
		if (k > 0 || ko > 0) superBulkScore(k, ko, kMul, koMul);

		// v204：本帧结算区间的 lane 掩码 —— 箭头特效 / 角色动作 / 喷溅共用同一份扫描结果。
		// 这样跳读抽样把音符省掉时，按钮特效和人物动作也不会缺拍（喷溅 v199 起就是这个机制）。
		var fxOnTick:Bool = ClientPrefs.data.superPerf && (ClientPrefs.data.strumFx || ClientPrefs.data.charAnim);
		var needSplash:Bool = ClientPrefs.data.spSplashFx;
		// v277：长条持续喷溅也要靠这次扫描刷新 spHoldEnd（每侧每轨的长按截止时间）
		// v279：长条喷溅需要这次扫描刷新 spHoldEnd（超性路径全靠它），不能受 splashFx 约束
		if (ClientPrefs.data.spBetterHoldSplash) needSplash = true;
		if (spSettlePtr > settleFrom && (fxOnTick || needSplash))
		{
			spScanSettleLanes(settleFrom, spSettlePtr);
			if (fxOnTick)
			{
				spFxMaskP |= spScanP;
				spFxMaskO |= spScanO;
			}
			if (ClientPrefs.data.spSplashFx) spSplashEmit();
		}

		// v277：长按喷溅每帧推进（放在扫描外面，长按期间即使没有新音符命中也要保持喷溅跟随）
		// v279：长按喷溅是独立开关，不再依赖短喷溅总开关 splashFx
		//（原来卡 splashFx，关了短喷溅整套长条特效就不工作，表现就是「开了没反应」）
		if (ClientPrefs.data.spBetterHoldSplash) spHoldSplashTick();

		// 判定图 / 连击字：默认照弹。艺术字限速开关开 = 最多 60 次/秒；关 = 不限速（每帧都弹）
		// 玩家侧有命中：按原版口径弹评级+连击；
		// 纯对手侧：只有开了「连击含对手物量」才弹连击数字（且连击字开），否则一律不弹
		var wantOppOnly:Bool = cpuControlled && ClientPrefs.data.comboWithOpponent && ClientPrefs.data.showComboText;
		var wantedPopup:Bool = (k > 0)
			? (ClientPrefs.data.showRatingPopup || ClientPrefs.data.showComboText)
			: (ko > 0 && wantOppOnly);
		if ((k > 0 || ko > 0) && wantedPopup
			&& (!ClientPrefs.data.artRateLimit || t - spLastArt >= spArtIntervalMs()))
		{
			spLastArt = t;
			if (spGhost == null)
			{
				spGhost = new Note(0, 0, null);
				spGhost.mustPress = true;
				spGhost.ignoreNote = true;
				spGhost.scrollFactor.set();
			}
			spGhost.strumTime = t;
			// 自动播放 + 连击含对手物量：弹出来的数字用「自己物量 + 对方物量」，真实 combo 不受影响
			var dispCombo:Null<Int> = wantOppOnly ? (combo + oppHits) : null;
			// k = 玩家侧命中数；只有对手侧有音符（k == 0）时只弹连击数字，不弹评级图标
			popUpScore(spGhost, true, k < 1, dispCombo);
		}

		// 2) 视觉：真箭头照旧按原版方式物化（碰上限就停手，不整段吞箭头）；
		//    只有游标落后判定线太多时，才丢掉「已经过线、反正看不见」的音符（spDropPassedNotes）。
	}


	/** 按当前各判定计数重算总分：perfect*500 + sick*350 + good*200 + bad*100 + shit*50 - miss*10 */
	public function recalcSongScore():Void
	{
		if (practiceMode) return;
		if (cpuControlled)
		{
			songScore = songNotes * 500.0;
			return;
		}
		var sc:Float = 0;
		for (r in ratingsData) sc += r.hits * 1.0 * r.score;
		sc -= songMisses * 10.0;
		songScore = sc;
	}

	/** 把 64 位分数格式化成不带科学计数法的整数字符串 */
	public static function fmtBig(v:Float):String
	{
		if (v != v) return '0';
		var neg:Bool = v < 0;
		if (neg) v = -v;
		var whole:Float = Math.ffloor(v);
		var str:String = Std.string(whole);
		if (str.indexOf('e') >= 0 || str.indexOf('E') >= 0)
		{
			var out:String = '';
			var d:Float = whole;
			if (d < 1) out = '0';
			while (d >= 1)
			{
				var m:Int = Std.int(d % 10);
				out = Std.string(m) + out;
				d = Math.ffloor(d / 10);
			}
			str = out;
		}
		return (neg ? '-' : '') + str;
	}

	/** 存档仍是 Int32，超出就夹到上限而不是溢出成负数 */
	public static function clampInt(v:Float):Int
	{
		if (v > 2147483647) return 2147483647;
		if (v < -2147483648) return -2147483648;
		return Std.int(v);
	}

	private function setHudLine(i:Int, val:String):Void
	{
		if (i < 0 || i >= hudTexts.length) return;
		var t:FlxText = hudTexts[i];
		if (t.text != val) t.text = val;
	}

	private function fmtPct(v:Float):String
	{
		return Std.string(Math.floor(v * 1000) / 1000);
	}

	public dynamic function updateScore(miss:Bool = false)
	{
		var ret:Dynamic = callOnScripts('preUpdateScore', [miss], true);
		if (ret == LuaUtils.Function_Stop)
			return;

		// ===== Optimization Pack: 记分板走统一口径 =====
		scoreTxt.text = '${buildHudText()}\n';

		if (!miss && !cpuControlled)
			doScoreBop();

		callOnScripts('onUpdateScore', [miss]);
	}

	public dynamic function fullComboFunction()
	{
		var sicks:Int = ratingsData[1].hits;
		var goods:Int = ratingsData[2].hits;
		var bads:Int = ratingsData[3].hits;
		var shits:Int = ratingsData[4].hits;

		ratingFC = "";
		if(songMisses == 0)
		{
			if (bads > 0 || shits > 0) ratingFC = 'FC';
			else if (goods > 0) ratingFC = 'GFC';
			else if (sicks > 0 || perfects > 0) ratingFC = 'SFC';
		}
		else {
			if (songMisses < 10) ratingFC = 'SDCB';
			else ratingFC = 'Clear';
		}
	}

	public function doScoreBop():Void {
		if(!ClientPrefs.data.scoreZoom)
			return;

		if(scoreTxtTween != null)
			scoreTxtTween.cancel();

		scoreTxt.scale.x = 1.075;
		scoreTxt.scale.y = 1.075;
		scoreTxtTween = FlxTween.tween(scoreTxt.scale, {x: 1, y: 1}, 0.2, {
			onComplete: function(twn:FlxTween) {
				scoreTxtTween = null;
			}
		});
	}

	public function setSongTime(time:Float)
	{
		if(time < 0) time = 0;

		FlxG.sound.music.pause();
		vocals.pause();
		opponentVocals.pause();

		FlxG.sound.music.time = time;
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		FlxG.sound.music.play();

		if (Conductor.songPosition <= vocals.length)
		{
			vocals.time = time;
			opponentVocals.time = time;
			#if FLX_PITCH
			vocals.pitch = playbackRate;
			opponentVocals.pitch = playbackRate;
			#end
		}
		vocals.play();
		opponentVocals.play();
		Conductor.songPosition = time;

		// v258：跳转后把「节 / BPM / 结算游标 / 长按状态」全部对齐到新时间轴
		syncAfterSeek(time);
	}

	/**
	 * v258：时间跳转之后的收尾。
	 * Conductor.songPosition 变了，但 curStep / curSection / stepsToDo / Conductor.bpm
	 * 全都是「一路推进过来」的状态，必须直接重算，不能指望 updateSection 的 while 循环补。
	 * 亿级谱面节数上万，靠 while 一节一节补会卡一下，而且 SONG.notes 在表驱动模式下是骨架，
	 * 节长读不到 sectionBeats（只有 lengthInSteps），所以这里按节长累加自己算。
	 */
	private function syncAfterSeek(t:Float):Void
	{
		// 1) BPM：定位 t 落在哪个 BPM 段（bpmChangeMap 由 mapBPMChanges 建，最大几十条）
		try
		{
			var ch:Dynamic = Conductor.getBPMFromSeconds(t);
			if (ch != null && ch.bpm != null && ch.bpm > 0) Conductor.bpm = ch.bpm;
		}
		catch (e:Dynamic) {}

		// 2) step：Conductor.bpm 已对齐，这里算出来的 curStep 才准
		//    和 MusicBeatState.updateCurStep 同一套算式，直接内联，不从 t 以外的地方取状态
		var lc:Dynamic = Conductor.getBPMFromSeconds(t);
		if (lc != null)
		{
			var shit:Float = ((t - ClientPrefs.data.noteOffset) - lc.songTime) / lc.stepCrochet;
			curDecStep = lc.stepTime + shit;
			curStep = lc.stepTime + Math.floor(shit);
		}

		// 3) 节：按每节 step 数累加，找 curStep 落在哪一节，并给出这一节的结束 step
		var nSec:Int = 0;
		if (ChartCache.active && ChartCache.sections != null)
			nSec = ChartCache.sectionCount;
		else if (SONG != null && SONG.notes != null)
			nSec = SONG.notes.length;

		var acc:Int = 0;
		var sec:Int = 0;
		var secEnd:Int = 16;
		if (nSec > 0)
		{
			for (i in 0...nSec)
			{
				var len:Int = 16;
				if (ChartCache.active)
				{
					var l2:Dynamic = ChartCache.sections[i].lengthInSteps;
					if (l2 != null) len = Std.int(l2);
				}
				else if (SONG.notes[i] != null)
				{
					// SwagSection 里没有 lengthInSteps，只有 sectionBeats（1 beat = 4 steps）
					var sb:Null<Float> = SONG.notes[i].sectionBeats;
					var be:Float = (sb == null) ? 4 : sb;
					len = Std.int(Math.round(be * 4));
				}
				if (len <= 0) len = 16;
				acc += len;
				sec = i;
				secEnd = acc;
				if (curStep < acc) break;
			}
		}
		curSection = sec;
		stepsToDo = secEnd;

		// 3b) 补一次 sectionHit：镜头左右、角色站位、节相关回调都是「切节时」才刷新的，
		// 直接改 curSection 不会触发它，不补的话会停在跳转前的镜头位置
		try { sectionHit(); } catch (e:Dynamic) {}

		// 4) 表驱动模式的两个游标：结算（记账）与生成
		if (ChartCache.active)
		{
			var ub:Int = ChartCache.upperBoundTime(t);
			if (ub < 0) ub = 0;
			if (ub > ChartCache.total) ub = ChartCache.total;
			spSettlePtr = ub;
			if (ChartCache.cursor < ub) ChartCache.cursor = ub;
		}

		// 5) 长按状态：旧时间轴上的按住截止时间全部作废
		for (i in 0...MultiK.laneSlots()) spHoldEnd[i] = 0;
		clearHoldSplashes();   // v277：长按喷溅跟着时间轴一起清
		spHoldLastT = t;
		spLastArt = t;
		endingSong = false;

		v243SkipFrame = 0;
		spFxMaskP = 0;
		spFxMaskO = 0;
	}

	/** v258：跳转后箭头动画回到静止帧，否则上一个位置的 confirm/sus 动画会留在屏幕上 */
	private function resetHoldInputs():Void
	{
		for (i in 0...MultiK.laneSlots()) spHoldEnd[i] = 0;
		clearHoldSplashes();   // v277：长按喷溅跟着时间轴一起清
		spHoldLastT = Conductor.songPosition;
		if (playerStrums != null)
			for (s in playerStrums.members)
				if (s != null) s.playAnim('static');
		if (opponentStrums != null)
			for (s in opponentStrums.members)
				if (s != null) s.playAnim('static');
	}

	public function startNextDialogue() {
		dialogueCount++;
		callOnScripts('onNextDialogue', [dialogueCount]);
	}

	public function skipDialogue() {
		callOnScripts('onSkipDialogue', [dialogueCount]);
	}

	function startSong():Void
	{
		// v190：真正开录放到这一刻 —— 这时谱面已经完全建好，
		// 进谱面 / 加载资源 / 倒计时都不会被渲染的高帧率拖成「未响应」
		if (RenderRecorder.pending) RenderRecorder.arm();
		// v208：录制模式也等到这一刻再抓帧（加载/倒计时不进录像）
		if (LiveRecorder.armed) LiveRecorder.arm();

		// 渲染模式：一个音频都不播，时间轴交给固定步长推进
		if (RenderRecorder.active)
		{
			startingSong = false;
			@:privateAccess FlxG.sound.playMusic(inst._sound, 0, false);
			if (FlxG.sound.music != null)
			{
				FlxG.sound.music.pause();
				FlxG.sound.music.onComplete = null;
				songLength = FlxG.sound.music.length;
			}
			if (songLength <= 0) songLength = 180000;
			if (unspawnNotes.length > 0)
			{
				var last:Float = unspawnNotes[unspawnNotes.length - 1].strumTime;
				if (last > songLength) songLength = last;
			}
			Conductor.songPosition = 0;
			FlxTween.tween(timeBar, {alpha: 1}, 0.5, {ease: FlxEase.circOut});
			FlxTween.tween(timeTxt, {alpha: 1}, 0.5, {ease: FlxEase.circOut});
			setOnScripts('songLength', songLength);
			callOnScripts('onSongStart');
			return;
		}

		startingSong = false;

		@:privateAccess
		FlxG.sound.playMusic(inst._sound, 1, false);
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		FlxG.sound.music.onComplete = finishSong.bind();
		vocals.play();
		opponentVocals.play();

		if(startOnTime > 0) setSongTime(startOnTime - 500);
		startOnTime = 0;

		if(paused) {
			//trace('Oopsie doopsie! Paused sound');
			FlxG.sound.music.pause();
			vocals.pause();
			opponentVocals.pause();
		}

		// Song duration in a float, useful for the time left feature
		songLength = FlxG.sound.music.length;
		FlxTween.tween(timeBar, {alpha: 1}, 0.5, {ease: FlxEase.circOut});
		FlxTween.tween(timeTxt, {alpha: 1}, 0.5, {ease: FlxEase.circOut});

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence (with Time Left)
		if(autoUpdateRPC) DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter(), true, songLength);
		#end
		setOnScripts('songLength', songLength);
		callOnScripts('onSongStart');
	}

	var debugNum:Int = 0;
	private var noteTypes:Array<String> = [];
	private var eventsPushed:Array<String> = [];
	private function generateSong(dataPath:String):Void
	{
		// v348：开谱前先探一次皮肤图集能不能读，读不到就写进 noteSkin_debug.txt，
		// 之后就靠 Note.loadAtlasSafe 退默认皮肤，不会在构造第一颗音符时崩。
		if (MultiK.on())
		{
			var ekKey:String = MultiK.diamondSkin();
			var ekOK:Bool = false;
			try { ekOK = (Paths.getSparrowAtlas(ekKey) != null); } catch (e:Dynamic) { ekOK = false; }
			var chipKey:String = MultiK.chipSkinForPack();
			var chipOK:Bool = false;
			try { chipOK = (Paths.getSparrowAtlas(chipKey) != null); } catch (e:Dynamic) { chipOK = false; }
			var defOK:Bool = false;
			try { defOK = (Paths.getSparrowAtlas(Note.defaultNoteSkin) != null); } catch (e:Dynamic) { defOK = false; }
			Note.atlasDbg('开谱探针 keyCount=' + MultiK.laneCount()
				+ ' 菱形=' + ekKey + ' 可读=' + ekOK
				+ ' chip=' + chipKey + ' 可读=' + chipOK
				+ ' 默认=' + Note.defaultNoteSkin + ' 可读=' + defOK
				+ ' 材质包=' + ClientPrefs.data.noteSkin);
		}
		// FlxG.log.add(ChartParser.parse());
		songSpeed = PlayState.SONG.speed;
		songSpeedType = ClientPrefs.getGameplaySetting('scrolltype');
		switch(songSpeedType)
		{
			case "multiplicative":
				songSpeed = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed');
			case "constant":
				songSpeed = ClientPrefs.getGameplaySetting('scrollspeed');
		}

		var songData = SONG;
		Conductor.bpm = songData.bpm;

		curSong = songData.song;

		vocals = new FlxSound();
		opponentVocals = new FlxSound();
		try
		{
			if (songData.needsVoices)
			{
				var playerVocals = Paths.voices(songData.song, (boyfriend.vocalsFile == null || boyfriend.vocalsFile.length < 1) ? 'Player' : boyfriend.vocalsFile);
				vocals.loadEmbedded(playerVocals != null ? playerVocals : Paths.voices(songData.song));
				
				var oppVocals = Paths.voices(songData.song, (dad.vocalsFile == null || dad.vocalsFile.length < 1) ? 'Opponent' : dad.vocalsFile);
				if(oppVocals != null) opponentVocals.loadEmbedded(oppVocals);
			}
		}
		catch(e:Dynamic) {}

		#if FLX_PITCH
		vocals.pitch = playbackRate;
		opponentVocals.pitch = playbackRate;
		#end
		FlxG.sound.list.add(vocals);
		FlxG.sound.list.add(opponentVocals);

		inst = new FlxSound();
		try {
			inst.loadEmbedded(Paths.inst(songData.song));
		}
		catch(e:Dynamic) {}
		FlxG.sound.list.add(inst);

		notes = new FlxTypedGroup<Note>();
		noteGroup.add(notes);

		// v299：喷溅放最上层（学习 JSE 的层级）—— notes 之后再加，
		// 普通喷溅在下、长条喷溅在它上面，两者都盖住音符和长条。
		noteGroup.add(grpNoteSplashes);
		noteGroup.add(grpHoldSplashes);

		var noteData:Array<SwagSection>;

		// NEW SHIT
		noteData = songData.notes;

		var file:String = Paths.json(songName + '/events');
		#if MODS_ALLOWED
		if (FileSystem.exists(Paths.modsJson(songName + '/events')) || FileSystem.exists(file))
		#else
		if (OpenFlAssets.exists(file))
		#end
		{
			var eventsData:Array<Dynamic> = Song.loadFromJson('events', songName).events;
			for (event in eventsData) //Event Notes
				for (i in 0...event[1].length)
					makeEvent(event, i);
		}

		for (section in noteData)
		{
			for (songNotes in section.sectionNotes)
			{
				var daStrumTime:Float = songNotes[0];
				var laneN:Int = MultiK.laneCount();
				var daNoteData:Int = Std.int(songNotes[1] % laneN);
				var gottaHitNote:Bool = section.mustHitSection;

				// v319：多 K —— lane 0..n-1 是本节的一侧，n..2n-1 是另一侧
				if (songNotes[1] >= laneN)
				{
					gottaHitNote = !section.mustHitSection;
				}

				var oldNote:Note;
				if (unspawnNotes.length > 0)
					oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];
				else
					oldNote = null;

				var swagNote:Note = new Note(daStrumTime, daNoteData, oldNote);
				// v194：玩家只打对手谱面 —— 对手侧归玩家，自己侧转自动播放
				var oppTake:Bool = oppChartPlay && !gottaHitNote;
				var selfAuto:Bool = oppChartPlay && gottaHitNote;
				swagNote.mustPress = oppChartPlay ? !gottaHitNote : gottaHitNote;
				if (oppTake) oppLaneNotes.set(swagNote, true);
				else if (selfAuto) selfLaneNotes.set(swagNote, true);
				swagNote.sustainLength = songNotes[2];
				swagNote.gfNote = (section.gfSection && (songNotes[1]<laneN));
				swagNote.noteType = songNotes[3];
				if(!Std.isOfType(songNotes[3], String)) swagNote.noteType = ChartingState.noteTypeList[songNotes[3]]; //Backward compatibility + compatibility with Week 7 charts
				// v308：我方陷阱箭头 —— 不判、不 miss，也不计入我方物量（对手侧照打照算）
				var v308Trap:Bool = isTrapPlayerNote(swagNote);
				if (v308Trap) swagNote.ignoreNote = true;
				// v310：假物量 —— 这颗音符自己的倍率（陷阱恒 1，也不消耗倍率位）
				swagNote.noteMul = NoteMultiplier.nextMul(swagNote.mustPress, daStrumTime, v308Trap);

				swagNote.scrollFactor.set();

				unspawnNotes.push(swagNote);
				// v201：开启=只统计对手谱面（自己谱面自动播放不计）；关闭=按谱面侧正常分
				// v310：分母也要按倍率累加，否则和命中数（也乘了倍率）对不上
				if (oppChartPlay)
				{
					if (oppTake && !v308Trap) notesPlayerTotal += swagNote.noteMul;
				}
				else if (gottaHitNote)
				{
					if (!v308Trap) notesPlayerTotal += swagNote.noteMul;
				}
				else notesOppTotal += swagNote.noteMul;

				final susLength:Float = swagNote.sustainLength / Conductor.stepCrochet;
				final floorSus:Int = Math.floor(susLength);

				if(floorSus > 0) {
					for (susNote in 0...floorSus + 1)
					{
						oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];

						var sustainNote:Note = new Note(daStrumTime + (Conductor.stepCrochet * susNote), daNoteData, oldNote, true);
						sustainNote.mustPress = oppChartPlay ? !gottaHitNote : gottaHitNote;
						if (oppTake) oppLaneNotes.set(sustainNote, true);
						else if (selfAuto) selfLaneNotes.set(sustainNote, true);
						sustainNote.gfNote = (section.gfSection && (songNotes[1]<laneN));   // v321：按列数判，9K 不再按 4
						sustainNote.noteType = swagNote.noteType;
						if (v308Trap) sustainNote.ignoreNote = true;   // v308：陷阱长条的每一段也一起豁免
						sustainNote.spStepMs = Conductor.stepCrochet;   // v238：长条段自己那一格的时长
						sustainNote.scrollFactor.set();
						sustainNote.parent = swagNote;
						unspawnNotes.push(sustainNote);
						swagNote.tail.push(sustainNote);

						sustainNote.correctionOffset = swagNote.height / 2;
						if(!PlayState.isPixelStage)
						{
							if(oldNote.isSustainNote)
							{
								oldNote.scale.y *= Note.SUSTAIN_SIZE / oldNote.frameHeight;
								oldNote.scale.y /= playbackRate;
								oldNote.updateHitbox();
							}

							if(ClientPrefs.data.downScroll)
								sustainNote.correctionOffset = 0;
						}
						else if(oldNote.isSustainNote)
						{
							oldNote.scale.y /= playbackRate;
							oldNote.updateHitbox();
						}

						if (gottaHitNote) sustainNote.x += FlxG.width / 2; // general offset（位置按谱面侧，与由谁打无关）
						else if(ClientPrefs.data.middleScroll)
						{
							sustainNote.x += 310;
							if(daNoteData >= Std.int(MultiK.laneCount() * 0.5)) // v321：右半边按列数分
								sustainNote.x += FlxG.width / 2 + 25;
						}
					}
				}

				if (gottaHitNote)
				{
					swagNote.x += FlxG.width / 2; // general offset
				}
				else if(ClientPrefs.data.middleScroll)
				{
					swagNote.x += 310;
					if(daNoteData >= Std.int(MultiK.laneCount() * 0.5)) // v321：右半边按列数分
					{
						swagNote.x += FlxG.width / 2 + 25;
					}
				}

				if(!noteTypes.contains(swagNote.noteType)) {
					noteTypes.push(swagNote.noteType);
				}
			}
		}
		for (event in songData.events) //Event Notes
			for (i in 0...event[1].length)
				makeEvent(event, i);

		// 缓存模式：把二进制表里出现过的所有 noteType 提前登记，供贴图预加载
		if (ChartCache.active && noteTypes != null)
		{
			for (t in ChartCache.types)
				if (t != null && !noteTypes.contains(t)) noteTypes.push(t);
		}

		unspawnNotes.sort(sortByTime);
		generatedMusic = true;
	}

	private var cacheToastTxt:FlxText = null;
	private var cacheToastTmr:Float = 0;

	private function cacheHotkeys():Void
	{
		#if desktop
		if (FlxG.keys.justPressed.F7)
			cacheSnapshotPrompt();
		else if (FlxG.keys.justPressed.F8)
			cacheCycleLabel();
		else if (FlxG.keys.justPressed.F9)
			cacheRenamePrompt();
		else if (FlxG.keys.justPressed.DELETE)
			cacheDeleteCurrent();
		#end
	}

	private function cacheToast(msg:String):Void
	{
		if (cacheToastTxt != null)
		{
			remove(cacheToastTxt);
			cacheToastTxt.destroy();
		}
		cacheToastTxt = new FlxText(0, FlxG.height * 0.12, 0, msg, 22);
		cacheToastTxt.setBorderStyle(FlxTextBorderStyle.OUTLINE, FlxColor.BLACK, 2);
		cacheToastTxt.screenCenter(X);
		cacheToastTxt.cameras = [camHUD];
		add(cacheToastTxt);
		cacheToastTmr = 3.0;
	}

	private function cacheSnapshotPrompt():Void
	{
		if (ChartCache.label.length < 1) return;
		var def:String = 'snap_' + Std.string(ChartCache.total);
		openSubState(new CacheNamingSubstate(Lang.t('cn_save_title') + ChartCache.label + (Lang.isEn() ? ')' : '）'), def, function(name:String) {
			if (name == null) return;
			var n:String = ChartCache.safeName(name);
			if (n.length < 1) n = def;
			if (ChartCache.snapshot(ChartCache.key, n))
			{
				ClientPrefs.data.cacheLabel = n;
				ClientPrefs.saveSettings();
				cacheToast('已保存档案: ' + n + '（F8 切换）');
			}
			else cacheToast('保存失败: ' + n);
		}));
	}

	private function cacheRenamePrompt():Void
	{
		if (ChartCache.label.length < 1) return;
		var oldLabel:String = ChartCache.label;
		openSubState(new CacheNamingSubstate(Lang.t('cn_rename_title') + oldLabel, oldLabel, function(name:String) {
			if (name == null) return;
			var n:String = ChartCache.safeName(name);
			if (n.length < 1 || n == oldLabel) return;
			if (ChartCache.rename(ChartCache.key, oldLabel, n))
			{
				ClientPrefs.data.cacheLabel = n;
				ClientPrefs.saveSettings();
				cacheToast('已重命名为: ' + n);
			}
			else cacheToast('重命名失败（目标已存在？）');
		}));
	}

	private function cacheCycleLabel():Void
	{
		var labs:Array<String> = ChartCache.labelsFor(ChartCache.key);
		if (labs.length < 2)
		{
			cacheToast('只有 ' + labs.length + ' 份档案（F7 保存新档案）');
			return;
		}
		var i:Int = labs.indexOf(ChartCache.label);
		var next:String = labs[(i + 1) % labs.length];
		ClientPrefs.data.cacheLabel = next;
		ClientPrefs.saveSettings();
		cacheToast('切换档案: ' + next + '，重新加载…');
		PauseSubState.restartSong(true);
	}

	private function cacheDeleteCurrent():Void
	{
		if (ChartCache.label.length < 1) return;
		var lab:String = ChartCache.label;
		ChartCache.remove(ChartCache.key, lab);
		var labs:Array<String> = ChartCache.labelsFor(ChartCache.key);
		ClientPrefs.data.cacheLabel = labs.length > 0 ? labs[0] : '';
		ClientPrefs.saveSettings();
		cacheToast('已删除档案: ' + lab);
	}

	/**
	 * 可视地平线：屏幕能看到的音符，在时间轴上对应多少毫秒。
	 * 音符位移速率 = 0.45 × songSpeed × multSpeed（像素/毫秒，与 Note.hx 一致）。
	 * 取 1.15 屏高度留一点缓冲，避免刚进屏幕就「迟到生成」。
	 */
	private function spVisHorizonMs():Float
	{
		var spd:Float = (songSpeed / playbackRate) * 0.45;
		if (spd < 0.05) spd = 0.05;
		var ms:Float = (FlxG.height * 1.15) / spd;
		if (ms < 300) ms = 300;
		if (ms > 2500) ms = 2500;
		return ms;
	}

	/** 游标落后判定线超过 SP_LAG_MAX 时，只丢已经过线、屏幕上根本看不见的音符 */
	private function spDropPassedNotes():Void
	{
		if (ChartCache.cursor >= ChartCache.total) return;
		var behind:Float = Conductor.songPosition - SP_LAG_MAX;
		if (ChartCache.times[ChartCache.cursor] < behind)
		{
			var idx:Int = spUpperBoundFrom(ChartCache.cursor, behind);
			// 落点若落在和弦中间，退回到这组的开头：绝不半个和弦丢掉、半个和弦留下
			var back:Int = 0;
			while (idx > ChartCache.cursor && back < 64
				&& Math.abs(ChartCache.times[idx - 1] - ChartCache.times[idx]) < SP_CLUSTER_MS)
			{
				idx--;
				back++;
			}
			v243SkipFrame += idx - ChartCache.cursor;
			ChartCache.cursor = idx;
		}
	}

	/** 当前已实例化的音符总数：显示中的 + 长条 + 已建待出队的。
	 *  口径对齐 JSE 的 limitNC，让「最大渲染音符数」真正卡住渲染对象数量。 */
	inline function spAliveNotes():Int
		return notes.countLiving();

	private function spawnCacheNotes(limit:Float):Void
	{
		// ===== v261：TE 式绘制层跳过（实验）=====
		// 不建 Note 对象，固定池按像素间距填；被跳过的只计数，不影响判定（判定在 superPerfTick）。
		if (Std.int(ClientPrefs.data.noteLimit) <= 0
			&& ClientPrefs.data.spTeDraw && ClientPrefs.data.superPerf && ChartCache.active
			&& ChartCache.times != null)
		{
			if (spNoteLayer == null)
			{
				spNoteLayer = new SpNoteLayer();
				add(spNoteLayer);
			}
			spNoteLayer.assign(Conductor.songPosition, limit);
			var teEnd:Int = ChartCache.upperBoundTime(Conductor.songPosition + limit);
			if (teEnd > ChartCache.cursor) ChartCache.cursor = teEnd;
			spNoteSpan(0, spNoteLayer.rendered);
			return;
		}

		if (ChartCache.cursor >= ChartCache.total) return;
		var built:Bool = false;
		var builtCnt:Int = 0;
		// ===== 同屏物量上限 =====
		// 超级性能模式不再用内部常量 240，直接吃「同屏物量上限」这个设置：>0 按设置值，0 = 不限制
		var cap:Int = Std.int(ClientPrefs.data.noteLimit);
		// 最大渲染音符数 = 唯一闸门（对齐 JSE 的 maxNotes 语义）：0 就是真不限制
		// 口径同 JSE 的 limitNC：显示中的音符 + 长条 + 已实例化待出队的，一起算
		var alive:Int = 0;
		if (cap > 0) alive = spAliveNotes();
		var t:Float = ChartCache.times[ChartCache.cursor];
		var ahead:Float = t - Conductor.songPosition;
		if (ahead >= limit) return;

		// ===== 超级性能模式：生成侧与原版一致（spawnTime 时间窗 + 同屏物量上限），
		// 不做「可视地平线」收紧：对象数量由同屏上限兜底，和弦不会因为窗口边界被切。 =====
		// 上限留一组余量：卡在边缘时也要能把当前这一整组和弦补完，不然会缺轨道
		if (cap > 0 && alive >= cap) return;

		// ===== 跳读（v161）：窗口内颗数远超预算时，二分定位 + 步长抽样，绝不逐颗走 =====
		// 条件：开了超级性能模式，且整表 + 检查点可用（分块模式没有 times 常驻，自动退回下面的原路径）
		if (ClientPrefs.data.superPerf && ClientPrefs.data.jumpRead && ChartCache.hasCk())
		{
			spJumpSpawn(limit, cap);
			return;
		}

		// ===== 物化分帧预算 =====
		// 一帧里新生成的音符数设个上限：60fps 下 160 颗，随帧时间等比放大。
		// 物化量原来由「时间窗」决定，密集段一帧能堆几百上千颗，这就是尖峰的来源。
		var budget:Int = Std.int(160 * (FlxG.elapsed * 60));
		if (budget < 48) budget = 48;
		if (budget > 960) budget = 960;
		// 追赶：游标已经落在可视时间窗内（ahead < 0）说明物化真的落后了，加倍预算
		if (ahead < 0) budget *= 2;

		// 本帧最后建出的那条的时间：用来保证「同一组和弦」要么整组建、要么整组不建
		var chordTime:Float = -1;

		while (ChartCache.cursor < ChartCache.total && builtCnt < budget)
		{
			ahead = ChartCache.times[ChartCache.cursor] - Conductor.songPosition;
			if (ahead >= limit) break;

			// 已经过线的音符不用建：超级性能模式下它们过线即裁，建出来下一帧就销毁，
			// 这是「建了又删」churn 的真正来源（二十几帧的卡顿就是它）。只推游标，不建对象。
			if (ClientPrefs.data.superPerf && ChartCache.times[ChartCache.cursor] < Conductor.songPosition)
			{
				// v266：渲染跳过 —— 这颗已经过线了，建出来下一帧就被裁，等于从没出现在屏幕上。
				// 计入「跳过」，和跳读抽样的跳过同一口径：
				//   跳过 = 本该画出来的颗数 − 实际画出来的颗数
				// 高 NPS + 同屏上限偏小时，这条 continue 会吃掉大量箭头，以前一颗不记，面板永远是 0。
				v243SkipFrame++;
				ChartCache.cursor++;
				continue;
			}

			var thisTime:Float = ChartCache.times[ChartCache.cursor];

			// 严格上限 + 整组准入（v264）：
			// 上限只卡在「整组和弦」的边界上，绝不建半个和弦。
			// 之前是「到 cap 就 break」，cursor 停在半组中间 —— 下一帧又从这半组的下一颗开始，
			// 而同一 strumTime 里 lane 号小的排在前面，于是永远是 0/1 键先建、2/3 键被饿死，
			// 高 NPS 段的观感就是「所有箭头都往一个键上跑」，不是平铺四个键。
			// 现在新组开始时先数这组有几颗，装不下就整组等下一帧，组内绝不中断。
			if (cap > 0)
			{
				var newGroup:Bool = (chordTime < 0 || Math.abs(thisTime - chordTime) >= SP_CLUSTER_MS);
				if (newGroup)
				{
					var groupLeft:Int = 1;
					var gj:Int = ChartCache.cursor;
					while (gj + 1 < ChartCache.total
						&& Math.abs(ChartCache.times[gj + 1] - thisTime) < SP_CLUSTER_MS) { gj++; groupLeft++; }
					if (alive + groupLeft > cap) break;
				}
			}
			buildCacheNote(ChartCache.cursor); if (cap > 0) alive++;
			ChartCache.cursor++;
			builtCnt++;
			built = true;
			chordTime = thisTime;

			// 预算用完后，把当前这个时间点的整组和弦补完再收工，避免一帧只出现半组箭头
			if (builtCnt >= budget)
			{
				while (ChartCache.cursor < ChartCache.total
					&& Math.abs(ChartCache.times[ChartCache.cursor] - thisTime) < SP_CLUSTER_MS
					&& ChartCache.times[ChartCache.cursor] - Conductor.songPosition < limit)
				{
					buildCacheNote(ChartCache.cursor); if (cap > 0) alive++;
					ChartCache.cursor++;
					built = true;
				}
				break;
			}
		}

		// 缓存表的「头」是升序的，但长条尾巴会造成乱序：一颗长条音符在 buildCacheNote 里会把自己
		// 的尾巴（strumTime = 头 + step×n）紧跟着压进队列，时间可能比后面那几颗头还大。
		// 转移队列是「只看队首」的（unspawnNotes[0].strumTime < time 才转移），一旦队首是这种
		// 远未来的尾巴，后面该出的音符全被卡住 → 表现为「和弦只剩左边 / 过一会才冒出来 / 吞箭头」。
		// 所以两种模式都要维持队列有序（可视地平线已经把队列压到几百~一千颗，排序开销可忽略）。
		if (built && ClientPrefs.data.sortSpawnNotes && unspawnNotes.length > 1)
			unspawnNotes.sort(sortByTime);

		// 兜底解锁：就算排序开关被关掉，队首被长条尾巴卡住时也拉一把——看前 32 颗里有没有该出的
		if (unspawnNotes.length > 1
			&& unspawnNotes[0].strumTime - Conductor.songPosition >= limit)
		{
			var scan:Int = Std.int(Math.min(33, unspawnNotes.length));
			for (i in 1...scan)
			{
				if (unspawnNotes[i].strumTime - Conductor.songPosition < limit)
				{
					unspawnNotes.sort(sortByTime);
					break;
				}
			}
		}
	}

	/** 可视地平线（v165）：音符从生成点到判定线的真实行程时间（毫秒）。
	 *  由 distance = 0.45 × songSpeed × Δt 反推：Δt = 屏幕高度 ÷ (0.45 × 谱面速度)。
	 *  只改「提前多久生成」，不改判定、不改滚动速度。 */
	private function spHorizonLimit(limit:Float):Float
	{
		if (!ClientPrefs.data.spHorizon) return limit;
		var lim:Float = ClientPrefs.data.spHorizonMs;
		if (lim <= 0)
		{
			var speed:Float = songSpeed * playbackRate;
			if (speed < 0.01) speed = 0.01;
			var pxPerMs:Float = 0.45 * speed;
			lim = (FlxG.height + 140.0) / pxPerMs;
		}
		if (lim < 120.0) lim = 120.0;
		if (lim > limit) lim = limit;
		return lim;
	}

	/** 跳读（v161）：二分定位窗口 + 步长抽样，把「逐颗走窗口」换成「只读预算内的下标」。
	 *  每帧成本 = log2(n) 次比较 + 最多 budget 次生成，与总物量和当前密度都无关。 */
	private function spJumpSpawn(limit:Float, cap:Int):Void
	{
		var now:Float = Conductor.songPosition;
		// 同屏口径：显示中的 + 长条 + 已建待出队的，和 spawnCacheNotes 一致
		var alive:Int = cap > 0 ? spAliveNotes() : 0;
		// ===== 可视地平线收紧（v165）=====
		// spawnTime 是 2000ms，但 distance = 0.45×speed×Δt，720p 下屏幕只能装住约 240ms 的音符：
		// 2 秒窗口里九成对象建在屏幕外，白占同屏上限、白烧每帧开销，屏幕上反而稀疏。
		limit = spHorizonLimit(limit);
		// 起点跳过已经过线的音符：它们由 superPerfTick 批量记账，建出来下一帧就被裁，纯 churn
		var start:Int = ChartCache.cursor;
		var past:Int = ChartCache.upperBoundTime(now);
		if (past > start) start = past;
		var end:Int = ChartCache.upperBoundTime(now + limit);
		if (end <= start)
		{
			if (end > ChartCache.cursor) ChartCache.cursor = end;
			spNoteSpan(0, 0);
			return;
		}

		var span:Int = end - start;
		// 预算来自设置：0 = 跟随同屏物量上限，>0 = 固定值（上限 960）
		var budget:Int = Std.int(ClientPrefs.data.jumpBudget);
		if (budget <= 0) budget = cap > 0 ? cap : SP_JUMP_BUDGET;
		if (budget > SP_JUMP_BUDGET) budget = SP_JUMP_BUDGET;
		// 同屏上限设成 0（不限制）时给个安全阀：收紧窗口后所有对象都落在屏幕内，几万颗会直接打死帧率
		// v205：安全阀同步放宽（2 万 → 20 万/帧）。物量上限设 0（不限）时，跳读预算最高按 20 万生效。
		if (cap <= 0 && budget > 200000) budget = 200000;
		if (cap > 0)
		{
			// 已经挂着的对象要扣掉，否则一帧就能冲破同屏上限
			var room:Int = cap - alive;
			if (room < budget) budget = room;
		}
		if (budget < 16) budget = 16;

		var builtCnt:Int = 0;

		if (span <= budget)
		{
			// 稀疏段：逐颗建，和弦完整，行为与旧路径完全一致（正常谱面永远走这条）
			var i:Int = start;
			while (i < end && (cap <= 0 || alive < cap))
			{
				buildCacheNote(i); if (cap > 0) alive++;
				i++;
				builtCnt++;
			}
		}
		else if (ClientPrefs.data.jumpSplit)
		{
			// ===== v205：分侧配额 =====
			// 每侧各自最多 budget 颗：对方物量再大也吃不掉我方的额度（合唱谱不会互相拖垮）。
			// 做法：先数一遍窗口内两侧各有多少颗，定各自步长；再逐颗按侧累加抽样，
			// 命中后连同「同侧、同毫秒、≤64 颗」的整组一起建 —— 同侧和弦绝不会断成半个。
			var cntP:Int = 0;
			var cntO:Int = 0;
			var sc:Int = start;
			while (sc < end)
			{
				if ((ChartCache.packs[sc] & (1 << 13)) != 0) cntP++; else cntO++;
				sc++;
			}
			var strideP:Float = cntP > budget ? cntP / budget : 1.0;
			var strideO:Float = cntO > budget ? cntO / budget : 1.0;

			// 同屏上限仍然是全局约束：两侧加起来不能冲破 cap
			var totalCap:Int = budget * 2;
			if (cap > 0)
			{
				var room:Int = cap - alive;
				if (totalCap > room) totalCap = room;
			}
			if (totalCap < 16) totalCap = 16;
			var hardCap:Int = budget * 2 + 4096;
			if (totalCap > hardCap) totalCap = hardCap;

			var accP:Float = 0.0;
			var accO:Float = 0.0;
			var usedP:Int = 0;
			var usedO:Int = 0;
			var i:Int = start;
			while (i < end && usedP + usedO < totalCap)
			{
				var isSelf:Bool = (ChartCache.packs[i] & (1 << 13)) != 0;
				var hitNow:Bool = false;
				if (isSelf)
				{
					accP += 1.0;
					if (accP >= strideP) { accP -= strideP; hitNow = usedP < budget; }
				}
				else
				{
					accO += 1.0;
					if (accO >= strideO) { accO -= strideO; hitNow = usedO < budget; }
				}
				if (!hitNow) { i++; continue; }

				// 退到本侧组头
				var g0:Int = i;
				var back:Int = 0;
				while (g0 > start && back < 64
					&& Math.abs(ChartCache.times[g0 - 1] - ChartCache.times[i]) < SP_CLUSTER_MS
					&& ((ChartCache.packs[g0 - 1] & (1 << 13)) != 0) == isSelf)
				{
					g0--;
					back++;
				}
				var g1:Int = i + 1;
				while (g1 < end && g1 - g0 < 64
					&& Math.abs(ChartCache.times[g1] - ChartCache.times[g0]) < SP_CLUSTER_MS
					&& ((ChartCache.packs[g1] & (1 << 13)) != 0) == isSelf)
					g1++;

				var k:Int = g0;
				while (k < g1 && usedP + usedO < totalCap && (cap <= 0 || alive < cap))
				{
					buildCacheNote(k); if (cap > 0) alive++;
					if (isSelf) usedP++; else usedO++;
					k++;
				}
				builtCnt = usedP + usedO;
				i = g1;
			}
		}
		else
		{
			// 密集段：以「和弦组」为单位抽样 —— 组内整组建，绝不出现「四键只出一两个」「整条轨道消失」
			var stride:Int = Std.int(span / budget);
			if (stride < 1) stride = 1;
			var nextFree:Int = start;
			var i:Int = start;
			var used:Int = 0;
			var guard:Int = 0;
			var guardMax:Int = budget * 4 + 64;
			while (used < budget && i < end && guard < guardMax)
			{
				guard++;
				if (i < nextFree)
				{
					i += stride;
					continue;
				}
				// 退回到本组的第一颗（同一毫秒 ±SP_CLUSTER_MS 视为一组）
				var g0:Int = i;
				var back:Int = 0;
				while (g0 > start && back < 64
					&& Math.abs(ChartCache.times[g0 - 1] - ChartCache.times[i]) < SP_CLUSTER_MS)
				{
					g0--;
					back++;
				}
				// 组右边界＝和「组头」比，并且硬限 64 颗。
				// 千万不能用「相邻两颗」串联：40 万颗/秒的段落里相邻间隔只有 0.0025ms，
				// 一串联就把整个窗口并成一个「组」，一帧建十万颗 → 直接卡死。
				var g1:Int = i + 1;
				while (g1 < end && g1 - g0 < 64
					&& Math.abs(ChartCache.times[g1] - ChartCache.times[g0]) < SP_CLUSTER_MS)
					g1++;
				// 整组必须建完：预算不够也要补齐这一组，否则会出现「四键只出左边两个、
				// 右边两个下一帧才补」的断组（同屏上限小的时候最明显）
				var k:Int = g0;
				var hardMax:Int = budget + 4096;   // 安全阀：任何情况下单帧新建不超这个数
				while (k < g1 && used < hardMax && (cap <= 0 || alive < cap))
				{
					buildCacheNote(k); if (cap > 0) alive++;
					used++;
					k++;
				}
				builtCnt = used;
				nextFree = g1;
				i = g1 + stride - 1;
				if (used >= budget) break;
			}
		}

		// v243：本帧抽样跳过的颗数（窗口内总颗数 - 实际物化的颗数）
		var v243SkipNow:Int = span - builtCnt;
		if (v243SkipNow > 0) v243SkipFrame += v243SkipNow;
		// 一步跳到窗口末尾：被跳过的音符不再逐颗走
		ChartCache.cursor = end;

		if (builtCnt > 0 && ClientPrefs.data.sortSpawnNotes && unspawnNotes.length > 1)
			unspawnNotes.sort(sortByTime);

		spNoteSpan(span, builtCnt);
	}

	// ===== 逐帧探针（v161）：每帧的「结算耗时 / 生成耗时 / 窗口颗数」写进 chartcache_log.txt =====
	// 每 120 帧（约 2 秒）一行，用来判断 20ms 到底花在哪一段，不再靠猜。
	private var spFrameNo:Int = 0;
	private var spAccSettle:Float = 0;
	private var spAccSpawn:Float = 0;
	private var spAccSpan:Float = 0;
	private var spAccBuilt:Float = 0;
	private var spMaxSettle:Float = 0;
	private var spMaxSpawn:Float = 0;
	private var spMaxSpan:Int = 0;
	private var spPrevStamp:Float = 0;

	/** 保留 d 位小数的固定格式（这个 Haxe 版本没有 Float.toFixed） */
	private static function fmtMs(v:Float, d:Int):String
	{
		var m:Float = 1.0;
		var i:Int = 0;
		while (i < d) { m *= 10.0; i++; }
		var r:Float = Math.round(v * m) / m;
		var str:String = Std.string(r);
		var dot:Int = str.indexOf('.');
		if (d <= 0) return (dot < 0) ? str : str.substr(0, dot);
		if (dot < 0) { str += '.'; dot = str.length - 1; }
		while (str.length - dot - 1 < d) str += '0';
		if (str.length - dot - 1 > d) str = str.substr(0, dot + 1 + d);
		return str;
	}
	private function spNoteSpan(span:Int, built:Int):Void
	{
		spAccSpan += span;
		spAccBuilt += built;
		if (span > spMaxSpan) spMaxSpan = span;
	}

	private function spFrameProbe(settleMs:Float, spawnMs:Float):Void
	{
		// 真实帧间隔（FlxG.elapsed 被引擎钳过上限，不能用来判断卡不卡）
		var stamp:Float = haxe.Timer.stamp();
		var dtMs:Float = spPrevStamp > 0 ? (stamp - spPrevStamp) * 1000.0 : 0;
		spPrevStamp = stamp;
		spFrameNo++;
		spAccSettle += settleMs;
		spAccSpawn += spawnMs;
		if (settleMs > spMaxSettle) spMaxSettle = settleMs;
		if (spawnMs > spMaxSpawn) spMaxSpawn = spawnMs;
		if (spFrameNo % SP_PROBE_EVERY != 0) return;

		var n:Float = SP_PROBE_EVERY;
		ChartCache.plog('[sp] f=' + spFrameNo + ' t=' + fmtMs(Conductor.songPosition / 1000, 1) + 's'
			+ ' frame=' + fmtMs(dtMs, 1) + 'ms'
			+ ' span=' + Std.int(spAccSpan / n) + '/' + spMaxSpan
			+ ' built=' + Std.int(spAccBuilt / n)
			+ ' settle=' + fmtMs(spAccSettle / n, 3) + '/' + fmtMs(spMaxSettle, 3) + 'ms'
			+ ' spawn=' + fmtMs(spAccSpawn / n, 3) + '/' + fmtMs(spMaxSpawn, 3) + 'ms'
			+ ' cursor=' + ChartCache.cursor);
		spAccSettle = 0; spAccSpawn = 0; spAccSpan = 0; spAccBuilt = 0;
		spMaxSettle = 0; spMaxSpawn = 0; spMaxSpan = 0;
	}

	// 从二进制表里实例化一个 note（逻辑与 generateSong 的内层循环一致）
	private function buildCacheNote(i:Int):Void
	{
		var p:Int = ChartCache.packs[i];
		// 毫秒 + pack 里 7 bit 的亚毫秒余数（1ms/128 ≈ 7.8µs），和弦不会被毫秒截断压成一格
		var daStrumTime:Float = ChartCache.times[i] + ((p >>> 25) & 127) / 128.0;
		var daNoteData:Int = p & 7;
		var ti:Int = (p >> 3) & 1023;
		var gottaHitNote:Bool = (p & (1 << 13)) != 0;
		var gfNoteFlag:Bool = (p & (1 << 14)) != 0;
		var secIdx:Int = (p >> 15) & 1023;
		var noteTypeStr:String = (ti < ChartCache.types.length) ? ChartCache.types[ti] : '';
		var stepCrochet:Float = ChartCache.stepFor(secIdx);

		var oldNote:Note = unspawnNotes.length > 0 ? unspawnNotes[unspawnNotes.length - 1] : null;

		var swagNote:Note = new Note(daStrumTime, daNoteData, oldNote);
		var oppTake:Bool = oppChartPlay && !gottaHitNote;
		var selfAuto:Bool = oppChartPlay && gottaHitNote;
		swagNote.mustPress = oppChartPlay ? !gottaHitNote : gottaHitNote;
		if (oppTake) oppLaneNotes.set(swagNote, true);
		else if (selfAuto) selfLaneNotes.set(swagNote, true);
		swagNote.sustainLength = ChartCache.susLens[i];
		swagNote.gfNote = gfNoteFlag;
		swagNote.noteType = noteTypeStr;
		// 超级性能模式下这些箭头只是视觉：不判、不 miss、不触发对手
		if (ClientPrefs.data.superPerf) swagNote.ignoreNote = true;
		// v308：普通模式下的我方陷阱箭头也一起豁免（超性本来就全豁免）
		var v310Trap:Bool = isTrapPlayerNote(swagNote);
		if (v310Trap) swagNote.ignoreNote = true;
		// v310：假物量 —— 这颗音符自己的倍率
		swagNote.noteMul = NoteMultiplier.nextMul(swagNote.mustPress, daStrumTime, v310Trap);
		swagNote.scrollFactor.set();
		unspawnNotes.push(swagNote);

		final susLength:Float = swagNote.sustainLength / stepCrochet;
		final floorSus:Int = Math.floor(susLength);

		if(floorSus > 0) {
			// v259：超级性能 + 更好的箭头吞噬 —— 长条不再逐格建 Note。
			// 原来是 floorSus+1 个对象，现在固定 2 个（一段 hold 贴图拉满 + 一段 holdend 收尾），
			// 对象数/内存/绘制从 O(长度) 变成 O(1)。
			// 这条路径的 Note 本来就 ignoreNote（不判、不 miss），判定全靠 packs 表，合并不影响成绩。
			// v272：合并本身就是「更好的长条吞噬」的核心 —— 一张贴图拉满整条才有得连续吞。
			// 开关关掉时必须退回去逐格建对象，否则长条还是合并版，观感和开着没区别。
			// v273：开关已删除，「更好的长条吞噬」直接固化 —— 合并长条恒开。
			var spMergeSus:Bool = ClientPrefs.data.superPerf && !PlayState.isPixelStage;
			if (spMergeSus) {
				var spSpeed:Float = (songSpeed > 0) ? songSpeed : 1;

				// 中段：一张 hold 贴图沿 Y 拉到整条长条（对应 TE 的 quad(piece, x, y, 1, len / tileH)）
				var midNote:Note = new Note(daStrumTime, daNoteData, swagNote, true);
				midNote.mustPress = oppChartPlay ? !gottaHitNote : gottaHitNote;
				if (oppTake) oppLaneNotes.set(midNote, true);
				else if (selfAuto) selfLaneNotes.set(midNote, true);
				midNote.gfNote = gfNoteFlag;
				midNote.noteType = swagNote.noteType;
				midNote.spStepMs = stepCrochet;
				midNote.ignoreNote = true;
				midNote.scrollFactor.set();
				midNote.parent = swagNote;
				// v346：改用自己的 colAnim（高 K 会按方向/菱形取帧名，colArray 只有 9 个会错位）
				midNote.animation.play(midNote.colAnim + 'hold');
				midNote.scale.y *= (Conductor.stepCrochet / 100 * 1.05 * spSpeed);
				midNote.scale.y *= Note.SUSTAIN_SIZE / midNote.frameHeight;
				midNote.scale.y /= playbackRate;
				midNote.spMergedSus = floorSus;
				// v286：长条生成整体回 v273 原版（用户要求移植 v273 的生成逻辑）
				midNote.scale.y *= floorSus;
				midNote.updateHitbox();
				midNote.correctionOffset = ClientPrefs.data.downScroll ? 0 : swagNote.height / 2;
				if (gottaHitNote) midNote.x += FlxG.width / 2;
				else if(ClientPrefs.data.middleScroll)
				{
					midNote.x += 310;
					if(daNoteData > 1) midNote.x += FlxG.width / 2 + 25;
				}
				unspawnNotes.push(midNote);
				swagNote.tail.push(midNote);

				// 尾段：holdend，位置照最后一格
				var endNote:Note = new Note(daStrumTime + (stepCrochet * floorSus), daNoteData, swagNote, true);
				endNote.mustPress = oppChartPlay ? !gottaHitNote : gottaHitNote;
				if (oppTake) oppLaneNotes.set(endNote, true);
				else if (selfAuto) selfLaneNotes.set(endNote, true);
				endNote.gfNote = gfNoteFlag;
				endNote.noteType = swagNote.noteType;
				endNote.spStepMs = stepCrochet;
				endNote.ignoreNote = true;
				endNote.scrollFactor.set();
				endNote.parent = swagNote;
				endNote.correctionOffset = ClientPrefs.data.downScroll ? 0 : swagNote.height / 2;
				// v289：恢复到 v286 —— v288 的尾段归一撤回，长条生成保持 v273 原样
				if (gottaHitNote) endNote.x += FlxG.width / 2;
				else if(ClientPrefs.data.middleScroll)
				{
					endNote.x += 310;
					if(daNoteData > 1) endNote.x += FlxG.width / 2 + 25;
				}
				unspawnNotes.push(endNote);
				swagNote.tail.push(endNote);
			} else
			for (susNote in 0...floorSus + 1)
			{
				oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];

				var sustainNote:Note = new Note(daStrumTime + (stepCrochet * susNote), daNoteData, oldNote, true);
				sustainNote.mustPress = oppChartPlay ? !gottaHitNote : gottaHitNote;
				if (oppTake) oppLaneNotes.set(sustainNote, true);
				else if (selfAuto) selfLaneNotes.set(sustainNote, true);
				sustainNote.gfNote = gfNoteFlag;
				sustainNote.noteType = swagNote.noteType;
				sustainNote.spStepMs = stepCrochet;   // v238：长条段自己那一格的时长
				if (ClientPrefs.data.superPerf || swagNote.ignoreNote) sustainNote.ignoreNote = true;
				sustainNote.scrollFactor.set();
				sustainNote.parent = swagNote;
				unspawnNotes.push(sustainNote);
				swagNote.tail.push(sustainNote);

				sustainNote.correctionOffset = swagNote.height / 2;
				if(!PlayState.isPixelStage)
				{
					if(oldNote.isSustainNote)
					{
						oldNote.scale.y *= Note.SUSTAIN_SIZE / oldNote.frameHeight;
						oldNote.scale.y /= playbackRate;
						oldNote.updateHitbox();
					}

					if(ClientPrefs.data.downScroll)
						sustainNote.correctionOffset = 0;
				}
				else if(oldNote.isSustainNote)
				{
					oldNote.scale.y /= playbackRate;
					oldNote.updateHitbox();
				}

				if (gottaHitNote) sustainNote.x += FlxG.width / 2;
				else if(ClientPrefs.data.middleScroll)
				{
					sustainNote.x += 310;
					if(daNoteData > 1) sustainNote.x += FlxG.width / 2 + 25;
				}
			}
		}

		if (gottaHitNote) swagNote.x += FlxG.width / 2;
		else if(ClientPrefs.data.middleScroll)
		{
			swagNote.x += 310;
			if(daNoteData > 1) swagNote.x += FlxG.width / 2 + 25;
		}

		if(noteTypes != null && !noteTypes.contains(swagNote.noteType)) noteTypes.push(swagNote.noteType);
	}

	// called only once per different event (Used for precaching)
	function eventPushed(event:EventNote) {
		eventPushedUnique(event);
		if(eventsPushed.contains(event.event)) {
			return;
		}

		stagesFunc(function(stage:BaseStage) stage.eventPushed(event));
		eventsPushed.push(event.event);
	}

	// called by every event with the same name
	function eventPushedUnique(event:EventNote) {
		switch(event.event) {
			case "Change Character":
				var charType:Int = 0;
				switch(event.value1.toLowerCase()) {
					case 'gf' | 'girlfriend' | '1':
						charType = 2;
					case 'dad' | 'opponent' | '0':
						charType = 1;
					default:
						var val1:Int = Std.parseInt(event.value1);
						if(Math.isNaN(val1)) val1 = 0;
						charType = val1;
				}

				var newCharacter:String = event.value2;
				addCharacterToList(newCharacter, charType);

			case 'Play Sound':
				Paths.sound(event.value1); //Precache sound
		}
		stagesFunc(function(stage:BaseStage) stage.eventPushedUnique(event));
	}

	function eventEarlyTrigger(event:EventNote):Float {
		var returnedValue:Null<Float> = callOnScripts('eventEarlyTrigger', [event.event, event.value1, event.value2, event.strumTime], true, [], [0]);
		if(returnedValue != null && returnedValue != 0 && returnedValue != LuaUtils.Function_Continue) {
			return returnedValue;
		}

		switch(event.event) {
			case 'Kill Henchmen': //Better timing so that the kill sound matches the beat intended
				return 280; //Plays 280ms before the actual position
		}
		return 0;
	}

	public static function sortByTime(Obj1:Dynamic, Obj2:Dynamic):Int
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1.strumTime, Obj2.strumTime);

	function makeEvent(event:Array<Dynamic>, i:Int)
	{
		var subEvent:EventNote = {
			strumTime: event[0] + ClientPrefs.data.noteOffset,
			event: event[1][i][0],
			value1: event[1][i][1],
			value2: event[1][i][2]
		};
		eventNotes.push(subEvent);
		eventPushed(subEvent);
		callOnScripts('onEventPushed', [subEvent.event, subEvent.value1 != null ? subEvent.value1 : '', subEvent.value2 != null ? subEvent.value2 : '', subEvent.strumTime]);
	}

	public var skipArrowStartTween:Bool = false; //for lua
	private function generateStaticArrows(player:Int):Void
	{
		var strumLineX:Float = ClientPrefs.data.middleScroll ? STRUM_X_MIDDLESCROLL : STRUM_X;
		var strumLineY:Float = ClientPrefs.data.downScroll ? (FlxG.height - 150) : 50;
		var laneN:Int = MultiK.laneCount();
		for (i in 0...laneN)
		{
			// FlxG.log.add(i);
			var targetAlpha:Float = 1;
			if (player < 1)
			{
				if(!ClientPrefs.data.opponentStrums && !oppChartPlay) targetAlpha = 0;
				else if(ClientPrefs.data.middleScroll) targetAlpha = 0.35;
			}

			var babyArrow:StrumNote = new StrumNote(strumLineX, strumLineY, i, player);
			babyArrow.downScroll = ClientPrefs.data.downScroll;
			if (!isStoryMode && !skipArrowStartTween)
			{
				//babyArrow.y -= 10;
				babyArrow.alpha = 0;
				FlxTween.tween(babyArrow, {/*y: babyArrow.y + 10,*/ alpha: targetAlpha}, 1, {ease: FlxEase.circOut, startDelay: 0.5 + (0.2 * i)});
			}
			else
				babyArrow.alpha = targetAlpha;

			if (player == 1)
				playerStrums.add(babyArrow);
			else
			{
				if(ClientPrefs.data.middleScroll)
				{
					babyArrow.x += 310;
					if(i >= Std.int(laneN * 0.5)) { //右半边
						babyArrow.x += FlxG.width / 2 + 25;
					}
				}
				opponentStrums.add(babyArrow);
			}

			strumLineNotes.add(babyArrow);
			babyArrow.postAddedToGroup();
		}
	}

	override function openSubState(SubState:FlxSubState)
	{
		stagesFunc(function(stage:BaseStage) stage.openSubState(SubState));
		if (paused)
		{
			if (FlxG.sound.music != null)
			{
				FlxG.sound.music.pause();
				vocals.pause();
				opponentVocals.pause();
			}
			FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if(!tmr.finished) tmr.active = false);
			FlxTween.globalManager.forEach(function(twn:FlxTween) if(!twn.finished) twn.active = false);
		}

		super.openSubState(SubState);
	}

	override function closeSubState()
	{
		super.closeSubState();
		
		stagesFunc(function(stage:BaseStage) stage.closeSubState());
		if (paused)
		{
			if (FlxG.sound.music != null && !startingSong)
			{
				resyncVocals();
			}
			FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if(!tmr.finished) tmr.active = true);
			FlxTween.globalManager.forEach(function(twn:FlxTween) if(!twn.finished) twn.active = true);

			paused = false;
			callOnScripts('onResume');
			resetRPC(startTimer != null && startTimer.finished);
		}
	}

	override public function onFocus():Void
	{
		if (health > 0 && !paused) resetRPC(Conductor.songPosition > 0.0);
		super.onFocus();
	}

	override public function onFocusLost():Void
	{
		#if DISCORD_ALLOWED
		if (health > 0 && !paused && autoUpdateRPC) DiscordClient.changePresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
		#end

		super.onFocusLost();
	}

	// Updating Discord Rich Presence.
	public var autoUpdateRPC:Bool = true; //performance setting for custom RPC things
	function resetRPC(?showTime:Bool = false)
	{
		#if DISCORD_ALLOWED
		if(!autoUpdateRPC) return;

		if (showTime)
			DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter(), true, songLength - Conductor.songPosition - ClientPrefs.data.noteOffset);
		else
			DiscordClient.changePresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
		#end
	}

	function resyncVocals():Void
	{
		if(finishTimer != null) return;
		if(RenderRecorder.active) return; // 渲染模式没有音频，不能被 music.time 拉回去

		vocals.pause();
		opponentVocals.pause();

		FlxG.sound.music.play();
		#if FLX_PITCH FlxG.sound.music.pitch = playbackRate; #end
		Conductor.songPosition = FlxG.sound.music.time;
		if (Conductor.songPosition <= vocals.length)
		{
			vocals.time = Conductor.songPosition;
			#if FLX_PITCH vocals.pitch = playbackRate; #end
		}

		if (Conductor.songPosition <= opponentVocals.length)
		{
			opponentVocals.time = Conductor.songPosition;
			#if FLX_PITCH opponentVocals.pitch = playbackRate; #end
		}
		vocals.play();
		opponentVocals.play();
	}

	public var paused:Bool = false;
	public var canReset:Bool = true;
	var startedCountdown:Bool = false;
	var canPause:Bool = true;
	var freezeCamera:Bool = false;
	var allowDebugKeys:Bool = true;

	override public function update(elapsed:Float)
	{
		animFrameNo++;
		// 渲染模式：每帧固定推进 1/fps 秒，画面与机器快慢无关
		// v184：fixedTimestep 已关，一帧只有一次 update，掉帧就真的慢下来，不会偷帧
		if (RenderRecorder.active)
		{
			elapsed = RenderRecorder.step();
			RenderRecorder.applyTimeScale(elapsed);
		}
		if(!inCutscene && !paused && !freezeCamera) {
			FlxG.camera.followLerp = 2.4 * cameraSpeed * playbackRate;
			if(!startingSong && !endingSong && boyfriend.getAnimationName().startsWith('idle')) {
				boyfriendIdleTime += elapsed;
				if(boyfriendIdleTime >= 0.15) { // Kind of a mercy thing for making the achievement easier to get as it's apparently frustrating to some playerss
					boyfriendIdled = true;
				}
			} else {
				boyfriendIdleTime = 0;
			}
		}
		else FlxG.camera.followLerp = 0;

		if (!paused && !startingSong && ChartCache.key.length > 0)
			cacheHotkeys();

		// 记分板文本由 updateNativeHUD 统一维护


		if (cacheToastTxt != null)
		{
			cacheToastTmr -= elapsed;
			cacheToastTxt.alpha = Math.min(1, cacheToastTmr);
			if (cacheToastTmr <= 0)
			{
				remove(cacheToastTxt);
				cacheToastTxt.destroy();
				cacheToastTxt = null;
			}
		}

		callOnScripts('onUpdate', [elapsed]);

		super.update(elapsed);

		updateNativeHUD();

		setOnScripts('curDecStep', curDecStep);
		setOnScripts('curDecBeat', curDecBeat);

		if(botplayTxt != null && botplayTxt.visible) {
			botplaySine += 180 * elapsed;
			botplayTxt.alpha = 1 - Math.sin((Math.PI * botplaySine) / 180);
		}

		if (controls.PAUSE && startedCountdown && canPause)
		{
			var ret:Dynamic = callOnScripts('onPause', null, true);
			if(ret != LuaUtils.Function_Stop) {
				openPauseMenu();
			}
		}

		if(!endingSong && !inCutscene && allowDebugKeys)
		{
			if (controls.justPressed('debug_1'))
				openChartEditor();
			else if (controls.justPressed('debug_2'))
				openCharacterEditor();
		}

		if (healthBar.bounds.max != null && health > healthBar.bounds.max)
			health = healthBar.bounds.max;

		updateIconsScale(elapsed);
		updateIconsPosition();

		if (startedCountdown && !paused)
		{
			// v184：渲染模式只认固定步长，绝不跟音频时钟或真实时间走
			if (RenderRecorder.active)
				Conductor.songPosition += elapsed * 1000 * playbackRate;
			else if (!startingSong && FlxG.sound.music != null && FlxG.sound.music.playing)
			{
				var musicTime:Float = FlxG.sound.music.time;
				if (musicTime > Conductor.songPosition) Conductor.songPosition = musicTime;
				else Conductor.songPosition += FlxG.elapsed * 1000 * playbackRate;
			}
			else
				Conductor.songPosition += FlxG.elapsed * 1000 * playbackRate;

			// 渲染模式没有音频时钟，onComplete 不会自己触发，这里自己收尾
			if (RenderRecorder.active && !endingSong && Conductor.songPosition > songLength + 2000)
				finishSong(true);
		}

		if (startingSong)
		{
			if (startedCountdown && Conductor.songPosition >= 0)
				startSong();
			else if(!startedCountdown)
				Conductor.songPosition = -Conductor.crochet * 5;
		}
		else if (!paused && updateTime)
		{
			var curTime:Float = Math.max(0, Conductor.songPosition - ClientPrefs.data.noteOffset);
			songPercent = (curTime / songLength);

			var songCalc:Float = (songLength - curTime);
			if(ClientPrefs.data.timeBarType == 'Time Elapsed') songCalc = curTime;

			var secondsTotal:Int = Math.floor(songCalc / 1000);
			if(secondsTotal < 0) secondsTotal = 0;

			if(ClientPrefs.data.timeBarType != 'Song Name')
				timeTxt.text = FlxStringUtil.formatTime(secondsTotal, false);
		}

		// v262：孤儿缩放保护 —— 不管哪个途径把镜头推上去（脚本直接 setProperty、事件漏触发、
		// 批量记账跳过对手命中），只要比默认值高 0.02 且持续 0.5 秒，就自动打开回弹。
		// 0.5 秒的延迟是为了不打断脚本自己的短 tween 特效。
		if (!camZooming && ClientPrefs.data.camZooms && FlxG.camera.zoom > defaultCamZoom + 0.02)
		{
			spOrphanZoom += elapsed;
			if (spOrphanZoom >= 0.5)
			{
				camZooming = true;
				spOrphanZoom = 0;
			}
		}
		else spOrphanZoom = 0;

		if (camZooming)
		{
			FlxG.camera.zoom = FlxMath.lerp(defaultCamZoom, FlxG.camera.zoom, Math.exp(-elapsed * 3.125 * camZoomingDecay * playbackRate));
			camHUD.zoom = FlxMath.lerp(1, camHUD.zoom, Math.exp(-elapsed * 3.125 * camZoomingDecay * playbackRate));
		}

		FlxG.watch.addQuick("secShit", curSection);
		FlxG.watch.addQuick("beatShit", curBeat);
		FlxG.watch.addQuick("stepShit", curStep);

		// RESET = Quick Game Over Screen
		if (!ClientPrefs.data.noReset && controls.RESET && canReset && !inCutscene && startedCountdown && !endingSong)
		{
			health = 0;
			trace("RESET = True");
		}
		doDeathCheck();

		// v204：掩码每帧从零重新累加 —— 本帧结算区间（superPerfTick）会写，必要时再逐音符补记
		spFxMaskP = 0;
		spFxMaskO = 0;

		v243SkipFrame = 0;
		if (unspawnNotes[0] != null || ChartCache.active)
		{
			var time:Float = spawnTime * playbackRate;
			if(songSpeed < 1) time /= songSpeed;
			if(unspawnNotes[0] != null && unspawnNotes[0].multSpeed < 1) time /= unspawnNotes[0].multSpeed;
			if (ClientPrefs.data.superPerf && ChartCache.active)
			{
				// 超级性能模式 / 高级流畅模式：批量结算 + 稀疏段照常物化（那些箭头只做视觉，不参与判定）
				var _tp0:Float = haxe.Timer.stamp();
				superPerfTick(time);
				var _tp1:Float = haxe.Timer.stamp();
				spawnCacheNotes(time);
				var _tp2:Float = haxe.Timer.stamp();
				spFrameProbe((_tp1 - _tp0) * 1000.0, (_tp2 - _tp1) * 1000.0);
			}
			else if (ChartCache.active) spawnCacheNotes(time);

			// 严格上限：队列往显示组转移这一步也要受「最大渲染音符数」约束。
			// 生成侧卡住了、转移侧照样能把 notes 冲破 —— 这是 PE073 两段式（队列→显示）独有的漏洞，
			// JSE 是生成即入组，不存在这条路径。
			var capShow:Int = Std.int(ClientPrefs.data.noteLimit);
			var aliveShow:Int = capShow > 0 ? notes.countLiving() : 0;
			// v273：两个吞箭头开关各管一档 —— 视觉菜单那个只管普通模式，优化菜单那个只管超级性能模式
			var overSwallowOn:Bool = ClientPrefs.data.superPerf
				? ClientPrefs.data.spBetterSwallowSp
				: ClientPrefs.data.spBetterSwallow;
			while (unspawnNotes.length > 0 && unspawnNotes[0].strumTime - Conductor.songPosition < time)
			{
				// v273：更好的吞噬箭头 —— JSE 式吞法。
				// JSE 的 spawnNotes 里，「已经过了判定线、还堵在队列里没轮到生成」的音符根本不建对象：
				// 直接 goodNoteHit(null, noteAlt) / opponentNoteHit(null, noteAlt) 把分数、血条、combo、动画
				// 一次性记掉，然后 notesAddedCount++ 往后跳。
				// PE073 的音符是提前 new 好的，「不建」做不到，就等价成「不摆」：
				// 从队列摘出来 → 摆到判定线位置 → 当场结算 → 立刻销毁。只走一遍记账，零渲染、零存活。
				// 关掉「更好的吞噬箭头」时这一整段不执行，行为和以前一模一样（照常摆出来、照常可能 miss）。
				if (overSwallowOn
					&& unspawnNotes[0].strumTime <= Conductor.songPosition - ClientPrefs.data.noteOffset)
				{
					var overNote:Note = unspawnNotes.shift();
					overNote.spawned = true;

					// 超级性能模式下被物化出来的稀疏段箭头是纯视觉的（ignoreNote 为 true），
					// 判定早就由 superPerfTick 按整表批量记过账了 —— 这里只能丢对象，
					// 绝不能再 goodNoteHit 一次，否则分数、血量、combo 全部翻倍。
					if (overNote.ignoreNote)
					{
						invalidateNote(overNote);
						continue;
					}

					notes.insert(0, overNote);
					var overOpp:Bool = isOppLane(overNote) || (!overNote.mustPress && !isSelfLane(overNote));
					var overGrp:FlxTypedGroup<StrumNote> = overOpp ? opponentStrums : playerStrums;
					var overStrum:StrumNote = (overNote.noteData >= 0 && overNote.noteData < overGrp.length) ? overGrp.members[overNote.noteData] : null;
					if (overStrum != null) overNote.followStrumNote(overStrum, (60 / SONG.bpm) * 1000, songSpeed / playbackRate);
					overNote.active = overNote.visible = false;
					if (overNote.mustPress) goodNoteHit(overNote);
					// v301：普通模式对手侧改走轻量结算（与遍历里 oppLiteHitNote 同一套），
					// 省掉 lua/hscript 回调和 notes.members.indexOf 的 O(n) 扫描 —— 高密度卡顿下吞得更快。
					else if (!ClientPrefs.data.superPerf) oppLiteHitNote(overNote);
					else opponentNoteHit(overNote);
					if (overNote.exists) invalidateNote(overNote);
					continue;
				}

				// 整组准入：队列里同一 strumTime 的一组要么全搬进 notes，要么全留在队列。
				// 只搬一半的话，先搬的那颗先到线、后面的还在队列里排队 —— 高 NPS 时
				// 表现出来的就是「渲染全挤在一个键上」。
				if (capShow > 0)
				{
					var headT2:Float = unspawnNotes[0].strumTime;
					var need2:Int = 1;
					var gi2:Int = 1;
					while (gi2 < unspawnNotes.length && need2 < 16
						&& Math.abs(unspawnNotes[gi2].strumTime - headT2) < 1.0) { need2++; gi2++; }
					if (aliveShow + need2 > capShow) break;
				}
				var dunceNote:Note = unspawnNotes[0];
				notes.insert(0, dunceNote);
				dunceNote.spawned = true;
				aliveShow++;

				// 超级性能模式下这些箭头纯视觉：跳过 lua/hscript 回调（原来每人一次 indexOf，物量大时是 O(n²) 尖峰）
				if (!ClientPrefs.data.superPerf)
				{
					callOnLuas('onSpawnNote', [notes.members.indexOf(dunceNote), dunceNote.noteData, dunceNote.noteType, dunceNote.isSustainNote, dunceNote.strumTime]);
					callOnHScript('onSpawnNote', [dunceNote]);
				}

				// 队首元素，直接 shift 走，省一次 indexOf + splice
				unspawnNotes.shift();
			}
		}

		if (generatedMusic)
		{
			if(!inCutscene)
			{
				if (ClientPrefs.data.superPerf && ChartCache.active)
				{
					// 超级性能模式 / 高级流畅模式：没有逐颗判定 → 不按键、不打 bot、不播箭头动画与角色打击动作
					// v188：但待机回落必须照做，否则单边演唱（另一方没唱）结束后我方会一直停在 sing 动画里
					playerDance();
				}
				else if(!cpuControlled)
					keysCheck();
				else
				{
					botLiteHit();
					playerDance();
				}

				// ===== Optimization Pack: 结算/HUD 节流刷新（33ms 一次，约每秒 30 次）=====
				if (ClientPrefs.data.throttleSettle && hudDirty && Conductor.songPosition >= hudLastFlush + 33)
				{
					hudDirty = false;
					hudLastFlush = Conductor.songPosition;
					RecalculateRating(false);
				}

				if(notes.length > 0)
				{
					if(startedCountdown)
					{
						var fakeCrochet:Float = (60 / SONG.bpm) * 1000;
						if (hideOverlapped > 0)
						{
							for (i in 0..._overlapLastY.length) _overlapLastY[i] = -1e9;
						}
						spFxOn = ClientPrefs.data.superPerf && (ClientPrefs.data.strumFx || ClientPrefs.data.charAnim);
						// v204：有整表缓存时掩码由本帧结算区间统一给出（见 superPerfTick），
						// 这里只给「没有表」的情况（普通谱面 / v7 分块）留逐音符补记
						var fxByTick:Bool = ChartCache.active && ChartCache.packs != null;
						notes.forEachAlive(function(daNote:Note)
						{
							var oppLane:Bool = isOppLane(daNote);
							// v194：位置/箭头按「谱面侧」判断，不再依赖 mustPress
							var oppSide:Bool = oppLane || (!daNote.mustPress && !isSelfLane(daNote));
							var strumGroup:FlxTypedGroup<StrumNote> = playerStrums;
							if(oppSide) strumGroup = opponentStrums;

							// 箭头打击特效记账：只要这颗音符「真的到点了」就记一笔（两侧都记）。
							// 只是位或，零遍历、零分配；动画次数由后面的每帧每轨上限压住。
							if (spFxOn && !fxByTick)
							{
								// 只在「刚过判定线」的那一小段记账（40ms 窗），
								// 否则长条会把箭头整段按亮
								var dtHit:Float = Conductor.songPosition - daNote.strumTime;
								if (dtHit >= 0 && dtHit < 40)
								{
									var fl:Int = daNote.noteData & 3;
									if (!oppSide) spFxMaskP |= 1 << fl; else spFxMaskO |= 1 << fl;
								}
							}

							// 超级性能模式：这些箭头只是视觉，碰到判定线就当场收掉，不再像原版那样多飘 350ms
							if (ClientPrefs.data.superPerf && daNote.ignoreNote)
							{
								// v238：长条不再「到点整段消失」，而是让它在过线后继续保持可见，
								// 交给下面的 clipToStrumNote 按判定线一点点吃掉。
								// v273：开关删除，多留半格固化（真正回收交给下面「吃完即收」；
								// 刚好卡在吃完那一帧收的话，浮点误差会让它提前几帧整块消失）。
								var spSlowSustain:Bool = daNote.isSustainNote;
								var spHideAt:Float = daNote.strumTime;
								if (spSlowSustain) {
									var spSegH:Float = (daNote.spStepMs > 0 ? daNote.spStepMs : Conductor.stepCrochet);
									// v259：合并段代表整条长条，收回时间按整条算，不然过一格就整条消失
									if (daNote.spMergedSus > 1) spSegH *= daNote.spMergedSus;
									spHideAt += spSegH * 1.5;
								}
								if (Conductor.songPosition >= spHideAt)
								{
									daNote.active = daNote.visible = false;
									invalidateNote(daNote);
									return;
								}
							}

							var strum:StrumNote = strumGroup.members[daNote.noteData];
							daNote.followStrumNote(strum, fakeCrochet, songSpeed / playbackRate);

							// v240/v241：把普通模式「长按一直按着按钮」的表现搬到超级性能模式。
							// 有整表时按住截止时间由 superPerfTick 按 packs 的 susLen 直接算好（见 spScanSettleLanes），
							// 这里只给「没有整表」（v7 分块 / 普通谱面）的路径留现场累积。
							if (ClientPrefs.data.superPerf && !fxByTick && daNote.isSustainNote && daNote.ignoreNote
								&& Conductor.songPosition >= daNote.strumTime)
							{
								var spSegMs:Float = (daNote.spStepMs > 0 ? daNote.spStepMs : Conductor.stepCrochet);
								// v259：合并段一格代表整条，按住截止时间要摊到整条
								if (daNote.spMergedSus > 1) spSegMs *= daNote.spMergedSus;
								var hEndN:Float = daNote.strumTime + spSegMs;
								if (hEndN > Conductor.songPosition)
								{
									var hIdx:Int = (oppSide ? MultiK.laneCount() : 0) + (daNote.noteData % MultiK.laneCount());
									if (hIdx >= 0 && hIdx < MultiK.laneSlots() && hEndN > spHoldEnd[hIdx]) spHoldEnd[hIdx] = hEndN;
								}
							}

							// ===== Optimization Pack: 关掉 All Notes 就不画；否则按重叠距离消隐 =====
							if (!ClientPrefs.data.showNotes)
								daNote.visible = false;
							else if (hideOverlapped > 0)
							{
								var nd:Int = daNote.noteData;
								if (nd >= 0 && nd < 32)
								{
									var laneKey:Int = (!oppSide ? 32 : 0) + nd;
									var prevY:Float = _overlapLastY[laneKey];
									if (prevY > -1e8 && Math.abs(daNote.y - prevY) < hideOverlapped)
										daNote.visible = false;
									else
									{
										daNote.visible = true;
										_overlapLastY[laneKey] = daNote.y;
									}
								}
								else daNote.visible = true;
							}

							// v301：兜底记账 —— 掉帧时同一帧内过线的对手箭头很多，wasGoodHit 可能还没置位，
							// 下面的「过晚」收尾就会直接把它杀掉，oppHits 少记一颗，对手命中率就不是 100%。
							// 只要已经过线、且从没结算过，就先补一次（hitByOpponent 保证不会重复记）。
							if (!daNote.mustPress && !daNote.hitByOpponent && !daNote.ignoreNote
								&& Conductor.songPosition >= daNote.strumTime)
							{
								if (!ClientPrefs.data.superPerf) oppLiteHitNote(daNote);
								else opponentNoteHit(daNote);
							}

							if(!daNote.mustPress && daNote.wasGoodHit && !daNote.hitByOpponent && !daNote.ignoreNote)
							{
								// v274：普通模式下对方箭头改用「我方 botplay」的结算方式（省掉 lua/hscript 回调
								// 和 notes.members.indexOf 的 O(n) 扫描），超性路径保持原样。
								if (!ClientPrefs.data.superPerf) oppLiteHitNote(daNote);
								else opponentNoteHit(daNote);
							}

							if(daNote.isSustainNote && strum.sustainReduce) daNote.clipToStrumNote(strum);

							// v270：长条被判定线吃干净（裁剪高度归零）就当场回收。
							// 以前只靠上面的 spHideAt 按时间硬收，收早了会「吃掉一半突然没了」，
							// 收晚了又占着对象；现在按可视高度判定，一帧不差。
							// v273：开关删除，这条行为固化。
							if (ClientPrefs.data.superPerf && daNote.ignoreNote && daNote.isSustainNote
								&& daNote.clipRect != null && daNote.clipRect.height <= 0.5)
							{
								daNote.active = daNote.visible = false;
								invalidateNote(daNote);
								return;
							}

							// Kill extremely late notes and cause misses
							// v271：合并长条的 strumTime 是**整条的起点**，它得活到整条走完。
							// 以前一律拿 strumTime + noteKillOffset（约 350ms）当死线，长条一长，
							// 吃到一半就被整根收掉 —— 观感就是「吃了一会儿突然没掉一大截」。
							var spLateBase:Float = daNote.strumTime;
							if (daNote.spMergedSus > 1)
								spLateBase += (daNote.spStepMs > 0 ? daNote.spStepMs : Conductor.stepCrochet) * daNote.spMergedSus;
							if (Conductor.songPosition - spLateBase > noteKillOffset)
							{
								if (daNote.mustPress && !cpuControlled && !daNote.ignoreNote && !endingSong && (daNote.tooLate || !daNote.wasGoodHit))
									noteMiss(daNote);

								daNote.active = daNote.visible = false;
								invalidateNote(daNote);
							}
						});
						if (spFxOn)
						{
							if (ClientPrefs.data.strumFx) spStrumFx();
							if (ClientPrefs.data.charAnim) spCharSing();
							// 掩码在帧首已经清零，这里只消费
						}
					}
					else
					{
						notes.forEachAlive(function(daNote:Note)
						{
							daNote.canBeHit = false;
							daNote.wasGoodHit = false;
						});
					}
				}
			}
			checkEventNote();
		}

		#if debug
		if(!endingSong && !startingSong) {
			if (FlxG.keys.justPressed.ONE) {
				KillNotes();
				FlxG.sound.music.onComplete();
			}
			if(FlxG.keys.justPressed.TWO) { //Go 10 seconds into the future :O
				setSongTime(Conductor.songPosition + 10000);
				clearNotesBefore(Conductor.songPosition);
			}
		}
		#end

		setOnScripts('cameraX', camFollow.x);
		setOnScripts('cameraY', camFollow.y);
		setOnScripts('botPlay', cpuControlled);
		callOnScripts('onUpdatePost', [elapsed]);
	}

	// Health icon updaters
	public dynamic function updateIconsScale(elapsed:Float)
	{
		var mult:Float = FlxMath.lerp(1, iconP1.scale.x, Math.exp(-elapsed * 9 * playbackRate));
		iconP1.scale.set(mult, mult);
		iconP1.updateHitbox();

		var mult:Float = FlxMath.lerp(1, iconP2.scale.x, Math.exp(-elapsed * 9 * playbackRate));
		iconP2.scale.set(mult, mult);
		iconP2.updateHitbox();
	}

	public dynamic function updateIconsPosition()
	{
		var iconOffset:Int = 26;
		iconP1.x = healthBar.barCenter + (150 * iconP1.scale.x - 150) / 2 - iconOffset;
		iconP2.x = healthBar.barCenter - (150 * iconP2.scale.x) / 2 - iconOffset * 2;
	}

	var iconsAnimations:Bool = true;
	function set_health(value:Float):Float // You can alter how icon animations work here
	{
		if(!iconsAnimations || healthBar == null || !healthBar.enabled || healthBar.valueFunction == null)
		{
			health = value;
			return health;
		}

		// update health bar
		health = value;
		var newPercent:Null<Float> = FlxMath.remapToRange(FlxMath.bound(healthBar.valueFunction(), healthBar.bounds.min, healthBar.bounds.max), healthBar.bounds.min, healthBar.bounds.max, 0, 100);
		healthBar.percent = (newPercent != null ? newPercent : 0);

		iconP1.animation.curAnim.curFrame = (healthBar.percent < 20) ? 1 : 0; //If health is under 20%, change player icon to frame 1 (losing icon), otherwise, frame 0 (normal)
		iconP2.animation.curAnim.curFrame = (healthBar.percent > 80) ? 1 : 0; //If health is over 80%, change opponent icon to frame 1 (losing icon), otherwise, frame 0 (normal)
		return health;
	}

	function openPauseMenu()
	{
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		persistentDraw = true;
		paused = true;

		if(FlxG.sound.music != null) {
			FlxG.sound.music.pause();
			vocals.pause();
			opponentVocals.pause();
		}
		if(!cpuControlled)
		{
			for (note in playerStrums)
				if(note.animation.curAnim != null && note.animation.curAnim.name != 'static')
				{
					note.playAnim('static');
					note.resetAnim = 0;
				}
		}
		openSubState(new PauseSubState());

		#if DISCORD_ALLOWED
		if(autoUpdateRPC) DiscordClient.changePresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
		#end
	}

	function openChartEditor()
	{
		// v197：编辑器要的是完整 sectionNotes。缓存 / 大谱面瘦身进来的 SONG 只是占位谱，
		// 直接给编辑器就是一张空谱，还会把空数组存回 json。这里按 json 完整重载一次。
		if (ChartCache.stubJson.length > 0 && isStubSong(SONG))
		{
			try
			{
				var fullChart:SwagSong = Song.loadFromJson(ChartCache.stubJson, ChartCache.stubFolder, true);
				if (fullChart != null)
				{
					SONG = fullChart;
					trace('[ChartEditor] full chart reloaded');
				}
			}
			catch (e:Dynamic) trace('[ChartEditor] full reload failed: ' + e);
		}
		// 编辑器里别留着上一首的缓存表，否则「测试播放」读到的还是旧表
		ChartCache.clear();
		ChartCache.stubJson = '';
		ChartCache.stubFolder = '';

		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		paused = true;
		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();
		chartingMode = true;

		#if DISCORD_ALLOWED
		DiscordClient.changePresence("Chart Editor", null, null, true);
		DiscordClient.resetClientID();
		#end

		MusicBeatState.switchState(new ChartingState());
	}

	function openCharacterEditor()
	{
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		paused = true;
		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();
		#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
		MusicBeatState.switchState(new CharacterEditorState(SONG.player2));
	}

	public var isDead:Bool = false; //Don't mess with this on Lua!!!
	function doDeathCheck(?skipHealthCheck:Bool = false) {
		if (((skipHealthCheck && instakillOnMiss) || health <= 0) && !practiceMode && !isDead)
		{
			var ret:Dynamic = callOnScripts('onGameOver', null, true);
			if(ret != LuaUtils.Function_Stop) {
				FlxG.animationTimeScale = 1;
				boyfriend.stunned = true;
				deathCounter++;

				paused = true;

				vocals.stop();
				opponentVocals.stop();
				FlxG.sound.music.stop();

				persistentUpdate = false;
				persistentDraw = false;
				FlxTimer.globalManager.clear();
				FlxTween.globalManager.clear();
				#if LUA_ALLOWED
				modchartTimers.clear();
				modchartTweens.clear();
				#end

				openSubState(new GameOverSubstate());

				// MusicBeatState.switchState(new GameOverState(boyfriend.getScreenPosition().x, boyfriend.getScreenPosition().y));

				#if DISCORD_ALLOWED
				// Game Over doesn't get his its variable because it's only used here
				if(autoUpdateRPC) DiscordClient.changePresence("Game Over - " + detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
				#end
				isDead = true;
				return true;
			}
		}
		return false;
	}

	public function checkEventNote() {
		while(eventNotes.length > 0) {
			var leStrumTime:Float = eventNotes[0].strumTime;
			if(Conductor.songPosition < leStrumTime) {
				return;
			}

			var value1:String = '';
			if(eventNotes[0].value1 != null)
				value1 = eventNotes[0].value1;

			var value2:String = '';
			if(eventNotes[0].value2 != null)
				value2 = eventNotes[0].value2;

			triggerEvent(eventNotes[0].event, value1, value2, leStrumTime);
			eventNotes.shift();
		}
	}

	public function triggerEvent(eventName:String, value1:String, value2:String, strumTime:Float) {
		var flValue1:Null<Float> = Std.parseFloat(value1);
		var flValue2:Null<Float> = Std.parseFloat(value2);
		if(Math.isNaN(flValue1)) flValue1 = null;
		if(Math.isNaN(flValue2)) flValue2 = null;

		switch(eventName) {
			case 'Hey!':
				var value:Int = 2;
				switch(value1.toLowerCase().trim()) {
					case 'bf' | 'boyfriend' | '0':
						value = 0;
					case 'gf' | 'girlfriend' | '1':
						value = 1;
				}

				if(flValue2 == null || flValue2 <= 0) flValue2 = 0.6;

				if(value != 0) {
					if(dad.curCharacter.startsWith('gf')) { //Tutorial GF is actually Dad! The GF is an imposter!! ding ding ding ding ding ding ding, dindinding, end my suffering
						dad.playAnim('cheer', true);
						dad.specialAnim = true;
						dad.heyTimer = flValue2;
					} else if (gf != null) {
						gf.playAnim('cheer', true);
						gf.specialAnim = true;
						gf.heyTimer = flValue2;
					}
				}
				if(value != 1) {
					boyfriend.playAnim('hey', true);
					boyfriend.specialAnim = true;
					boyfriend.heyTimer = flValue2;
				}

			case 'Set GF Speed':
				if(flValue1 == null || flValue1 < 1) flValue1 = 1;
				gfSpeed = Math.round(flValue1);

			case 'Add Camera Zoom':
				// v262：这个事件只做加法，缩回完全靠 camZooming 每帧回落。
				// 批量记账模式（超级性能）不逐颗调 opponentNoteHit，没人置 camZooming，
				// 结果就是「只放大、不缩回」。这里保底打开。
				camZooming = true;
				if(ClientPrefs.data.camZooms && FlxG.camera.zoom < 1.35) {
					if(flValue1 == null) flValue1 = 0.015;
					if(flValue2 == null) flValue2 = 0.03;

					FlxG.camera.zoom += flValue1;
					camHUD.zoom += flValue2;
				}

			case 'Play Animation':
				//trace('Anim to play: ' + value1);
				var char:Character = dad;
				switch(value2.toLowerCase().trim()) {
					case 'bf' | 'boyfriend':
						char = boyfriend;
					case 'gf' | 'girlfriend':
						char = gf;
					default:
						if(flValue2 == null) flValue2 = 0;
						switch(Math.round(flValue2)) {
							case 1: char = boyfriend;
							case 2: char = gf;
						}
				}

				if (char != null)
				{
					char.playAnim(value1, true);
					char.specialAnim = true;
				}

			case 'Camera Follow Pos':
				if(camFollow != null)
				{
					isCameraOnForcedPos = false;
					if(flValue1 != null || flValue2 != null)
					{
						isCameraOnForcedPos = true;
						if(flValue1 == null) flValue1 = 0;
						if(flValue2 == null) flValue2 = 0;
						camFollow.x = flValue1;
						camFollow.y = flValue2;
					}
				}

			case 'Alt Idle Animation':
				var char:Character = dad;
				switch(value1.toLowerCase().trim()) {
					case 'gf' | 'girlfriend':
						char = gf;
					case 'boyfriend' | 'bf':
						char = boyfriend;
					default:
						var val:Int = Std.parseInt(value1);
						if(Math.isNaN(val)) val = 0;

						switch(val) {
							case 1: char = boyfriend;
							case 2: char = gf;
						}
				}

				if (char != null)
				{
					char.idleSuffix = value2;
					char.recalculateDanceIdle();
				}

			case 'Screen Shake':
				var valuesArray:Array<String> = [value1, value2];
				var targetsArray:Array<FlxCamera> = [camGame, camHUD];
				for (i in 0...targetsArray.length) {
					var split:Array<String> = valuesArray[i].split(',');
					var duration:Float = 0;
					var intensity:Float = 0;
					if(split[0] != null) duration = Std.parseFloat(split[0].trim());
					if(split[1] != null) intensity = Std.parseFloat(split[1].trim());
					if(Math.isNaN(duration)) duration = 0;
					if(Math.isNaN(intensity)) intensity = 0;

					if(duration > 0 && intensity != 0) {
						targetsArray[i].shake(intensity, duration);
					}
				}


			case 'Change Character':
				var charType:Int = 0;
				switch(value1.toLowerCase().trim()) {
					case 'gf' | 'girlfriend':
						charType = 2;
					case 'dad' | 'opponent':
						charType = 1;
					default:
						charType = Std.parseInt(value1);
						if(Math.isNaN(charType)) charType = 0;
				}

				switch(charType) {
					case 0:
						if(boyfriend.curCharacter != value2) {
							if(!boyfriendMap.exists(value2)) {
								addCharacterToList(value2, charType);
							}

							var lastAlpha:Float = boyfriend.alpha;
							boyfriend.alpha = 0.00001;
							boyfriend = boyfriendMap.get(value2);
							boyfriend.alpha = lastAlpha;
							iconP1.changeIcon(boyfriend.healthIcon);
						}
						setOnScripts('boyfriendName', boyfriend.curCharacter);

					case 1:
						if(dad.curCharacter != value2) {
							if(!dadMap.exists(value2)) {
								addCharacterToList(value2, charType);
							}

							var wasGf:Bool = dad.curCharacter.startsWith('gf-') || dad.curCharacter == 'gf';
							var lastAlpha:Float = dad.alpha;
							dad.alpha = 0.00001;
							dad = dadMap.get(value2);
							if(!dad.curCharacter.startsWith('gf-') && dad.curCharacter != 'gf') {
								if(wasGf && gf != null) {
									gf.visible = true;
								}
							} else if(gf != null) {
								gf.visible = false;
							}
							dad.alpha = lastAlpha;
							iconP2.changeIcon(dad.healthIcon);
						}
						setOnScripts('dadName', dad.curCharacter);

					case 2:
						if(gf != null)
						{
							if(gf.curCharacter != value2)
							{
								if(!gfMap.exists(value2)) {
									addCharacterToList(value2, charType);
								}

								var lastAlpha:Float = gf.alpha;
								gf.alpha = 0.00001;
								gf = gfMap.get(value2);
								gf.alpha = lastAlpha;
							}
							setOnScripts('gfName', gf.curCharacter);
						}
				}
				reloadHealthBarColors();

			case 'Change Scroll Speed':
				if (songSpeedType != "constant")
				{
					if(flValue1 == null) flValue1 = 1;
					if(flValue2 == null) flValue2 = 0;

					var newValue:Float = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed') * flValue1;
					if(flValue2 <= 0)
						songSpeed = newValue;
					else
						songSpeedTween = FlxTween.tween(this, {songSpeed: newValue}, flValue2 / playbackRate, {ease: FlxEase.linear, onComplete:
							function (twn:FlxTween)
							{
								songSpeedTween = null;
							}
						});
				}

			case 'Set Property':
				try
				{
					var split:Array<String> = value1.split('.');
					if(split.length > 1) {
						LuaUtils.setVarInArray(LuaUtils.getPropertyLoop(split), split[split.length-1], value2);
					} else {
						LuaUtils.setVarInArray(this, value1, value2);
					}
				}
				catch(e:Dynamic)
				{
					var len:Int = e.message.indexOf('\n') + 1;
					if(len <= 0) len = e.message.length;
					#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
					addTextToDebug('ERROR ("Set Property" Event) - ' + e.message.substr(0, len), FlxColor.RED);
					#else
					FlxG.log.warn('ERROR ("Set Property" Event) - ' + e.message.substr(0, len));
					#end
				}

			case 'Play Sound':
				if(flValue2 == null) flValue2 = 1;
				FlxG.sound.play(Paths.sound(value1), flValue2);
		}

		stagesFunc(function(stage:BaseStage) stage.eventCalled(eventName, value1, value2, flValue1, flValue2, strumTime));
		callOnScripts('onEvent', [eventName, value1, value2, strumTime]);
	}

	function moveCameraSection(?sec:Null<Int>):Void {
		if(sec == null) sec = curSection;
		if(sec < 0) sec = 0;

		if(SONG.notes[sec] == null) return;

		if (gf != null && SONG.notes[sec].gfSection)
		{
			camFollow.setPosition(gf.getMidpoint().x, gf.getMidpoint().y);
			camFollow.x += gf.cameraPosition[0] + girlfriendCameraOffset[0];
			camFollow.y += gf.cameraPosition[1] + girlfriendCameraOffset[1];
			tweenCamIn();
			callOnScripts('onMoveCamera', ['gf']);
			return;
		}

		var isDad:Bool = (SONG.notes[sec].mustHitSection != true);
		moveCamera(isDad);
		callOnScripts('onMoveCamera', [isDad ? 'dad' : 'boyfriend']);
	}

	var cameraTwn:FlxTween;
	public function moveCamera(isDad:Bool)
	{
		if(isDad)
		{
			camFollow.setPosition(dad.getMidpoint().x + 150, dad.getMidpoint().y - 100);
			camFollow.x += dad.cameraPosition[0] + opponentCameraOffset[0];
			camFollow.y += dad.cameraPosition[1] + opponentCameraOffset[1];
			tweenCamIn();
		}
		else
		{
			camFollow.setPosition(boyfriend.getMidpoint().x - 100, boyfriend.getMidpoint().y - 100);
			camFollow.x -= boyfriend.cameraPosition[0] - boyfriendCameraOffset[0];
			camFollow.y += boyfriend.cameraPosition[1] + boyfriendCameraOffset[1];

			if (songName == 'tutorial' && cameraTwn == null && FlxG.camera.zoom != 1)
			{
				cameraTwn = FlxTween.tween(FlxG.camera, {zoom: 1}, (Conductor.stepCrochet * 4 / 1000), {ease: FlxEase.elasticInOut, onComplete:
					function (twn:FlxTween)
					{
						cameraTwn = null;
					}
				});
			}
		}
	}

	public function tweenCamIn() {
		if (songName == 'tutorial' && cameraTwn == null && FlxG.camera.zoom != 1.3) {
			cameraTwn = FlxTween.tween(FlxG.camera, {zoom: 1.3}, (Conductor.stepCrochet * 4 / 1000), {ease: FlxEase.elasticInOut, onComplete:
				function (twn:FlxTween) {
					cameraTwn = null;
				}
			});
		}
	}

	// v208：录制结束的保存询问用得到
	public var recPromptDone:Bool = false;
	public function resumeFinishSong():Void return finishSong();

	public function finishSong(?ignoreNoteOffset:Bool = false):Void
	{
		RenderRecorder.end(); // 渲完了，先把 ffmpeg 关掉再走结算

		// v208：录制模式 —— 先停音频、把编码收尾，再问「保不保存」，回车/ESC 决定
		if (LiveRecorder.engaged() && !recPromptDone)
		{
			recPromptDone = true;
			updateTime = false;
			if (FlxG.sound.music != null) FlxG.sound.music.volume = 0;
			if (vocals != null) { vocals.volume = 0; vocals.pause(); }
			if (opponentVocals != null) { opponentVocals.volume = 0; opponentVocals.pause(); }
			LiveRecorder.stopEncoding();
			openSubState(new substates.RecordSavePrompt());
			return;
		}
		updateTime = false;
		FlxG.sound.music.volume = 0;

		vocals.volume = 0;
		vocals.pause();
		opponentVocals.volume = 0;
		opponentVocals.pause();

		if(ClientPrefs.data.noteOffset <= 0 || ignoreNoteOffset) {
			endCallback();
		} else {
			finishTimer = new FlxTimer().start(ClientPrefs.data.noteOffset / 1000, function(tmr:FlxTimer) {
				endCallback();
			});
		}
	}


	public var transitioning = false;
	public function endSong()
	{
		MemoryUtil.enable(true);
		// v186：离开谱面后峰值继续保留（FPSCounter 常驻采样），不再退回单值显示
		//Should kill you if you tried to cheat
		if(!startingSong) {
			notes.forEach(function(daNote:Note) {
				if(daNote.strumTime < songLength - Conductor.safeZoneOffset) {
					health -= 0.05 * healthLoss;
				}
			});
			for (daNote in unspawnNotes) {
				if(daNote.strumTime < songLength - Conductor.safeZoneOffset) {
					health -= 0.05 * healthLoss;
				}
			}

			if(doDeathCheck()) {
				return false;
			}
		}

		timeBar.visible = false;
		timeTxt.visible = false;
		canPause = false;
		endingSong = true;
		camZooming = false;
		inCutscene = false;
		updateTime = false;

		deathCounter = 0;
		seenCutscene = false;

		#if ACHIEVEMENTS_ALLOWED
		var weekNoMiss:String = WeekData.getWeekFileName() + '_nomiss';
		checkForAchievement([weekNoMiss, 'ur_bad', 'ur_good', 'hype', 'two_keys', 'toastie', 'debugger']);
		#end

		var ret:Dynamic = callOnScripts('onEndSong', null, true);
		if(ret != LuaUtils.Function_Stop && !transitioning)
		{
			#if !switch
			var percent:Float = ratingPercent;
			if(Math.isNaN(percent)) percent = 0;
			if(!RenderRecorder.active) Highscore.saveScore(SONG.song, clampInt(songScore), storyDifficulty, percent);
			#end
			playbackRate = 1;

			if (chartingMode)
			{
				openChartEditor();
				return false;
			}

			if (isStoryMode)
			{
				campaignScore += songScore;
				campaignMisses += songMisses;

				storyPlaylist.remove(storyPlaylist[0]);

				if (storyPlaylist.length <= 0)
				{
					Mods.loadTopMod();
					FlxG.sound.playMusic(Paths.music('freakyMenu'));
					#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

					MusicBeatState.switchState(new StoryMenuState());

					// if ()
					if(!ClientPrefs.getGameplaySetting('practice') && !ClientPrefs.getGameplaySetting('botplay')) {
						StoryMenuState.weekCompleted.set(WeekData.weeksList[storyWeek], true);
						Highscore.saveWeekScore(WeekData.getWeekFileName(), clampInt(campaignScore), storyDifficulty);

						FlxG.save.data.weekCompleted = StoryMenuState.weekCompleted;
						FlxG.save.flush();
					}
					changedDifficulty = false;
				}
				else
				{
					var difficulty:String = Difficulty.getFilePath();

					trace('LOADING NEXT SONG');
					trace(Paths.formatToSongPath(PlayState.storyPlaylist[0]) + difficulty);

					FlxTransitionableState.skipNextTransIn = true;
					FlxTransitionableState.skipNextTransOut = true;
					prevCamFollow = camFollow;

					PlayState.SONG = Song.loadFromJson(PlayState.storyPlaylist[0] + difficulty, PlayState.storyPlaylist[0]);
					FlxG.sound.music.stop();

					LoadingState.loadAndSwitchState(new PlayState());
				}
			}
			else
			{
				trace('WENT BACK TO FREEPLAY??');
				Mods.loadTopMod();
				#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

				MusicBeatState.switchState(new FreeplayState());
				FlxG.sound.playMusic(Paths.music('freakyMenu'));
				changedDifficulty = false;
			}
			transitioning = true;
		}
		return true;
	}

	public function KillNotes() {
		while(notes.length > 0) {
			var daNote:Note = notes.members[0];
			daNote.active = false;
			daNote.visible = false;
			invalidateNote(daNote);
		}
		unspawnNotes = [];
		eventNotes = [];
	}

	public var totalPlayed:Int = 0;
	// v310：超性结算里两侧已经结过的「侧内颗数」（假物量按段求和要用）
	private var spLocalP:Int = 0;
	private var spLocalO:Int = 0;
	private var hudDirty:Bool = false;
	private var hudLastFlush:Float = 0;

	// ===== 超级性能模式（superPerf）=====
	private static inline var SP_DENSE_NPS:Int = 1200;   // 未来 1 秒内超过这么多颗 → 视线密度判定（备用）
	private static inline var SP_FAKE_COUNT:Int = 96;    // 假 Note 池大小（当前版本已停用）
	private static inline var SP_VISUAL_CAP:Int = 240;   // [已弃用] 超级性能模式改用「同屏物量上限」设置（0 = 不限制）
	private static inline var SP_LAG_MAX:Float = 300;    // 视觉游标最多落后判定线多少毫秒（超了只丢过线音符）
	// 「同一簇」判定容差（毫秒）：缓存把时间截断到整毫秒，谱面里相差零点几毫秒的音
	// 可能被切到相邻的两个毫秒格上；容差太小会把本来同时的四颗判成两组，
	// 上限/预算就会在两组之间切开 → 视觉上「四格变三格/一格」。放宽到 2ms。
	// 和弦组的判定容差：只把「同一个判定时刻」的箭头算一组（4 键谱就是 4 颗）。
	// 原来是 2.0ms，在 40 万颗/秒的段落里相邻和弦只差 0.0025ms，2ms 会把上百个和弦并成一组，
	// 一帧建几千颗 → 卡死。这里收到 0.06ms：只认真正同刻的和弦。
	private static inline var SP_CLUSTER_MS:Float = 0.06;
	private static inline var SP_FX_HOLD:Float = ART_CONFIRM_SEC;   // 箭头特效：某轨多久没命中就回 static（v198：与 105 BPM 的 confirm 时长一致）

	private static var SP_LANE_NAMES:Array<String> = ['LEFT', 'DOWN', 'UP', 'RIGHT'];
	private var spSettlePtr:Int = 0;                     // 已结算游标（ChartCache.times 下标）
	private var spAheadEnd:Int = 0;                      // 未来 1 秒窗口的结束下标
	private var spDense:Bool = false;                    // 本帧是否走假 Note
	private var spInited:Bool = false;
	private var spFakeGroup:FlxTypedGroup<Note>;
	private var spFakeNotes:Array<Note> = [];
	private var spGhost:Note;                     // 只用来弹判定图/连击字，不进任何组
	private var spLastArt:Float = -1e9;           // 上一次弹图的时间
	// ===== v198：打击反馈统一按 105 BPM =====
	// 评级艺术字、连击数字、箭头按下特效、喷溅全部走这套固定节拍，不再跟随谱面 BPM。
	// 105 BPM 的十六分正好 ≈142.86ms，是「一拍四下」的手感；105 BPM 的谱面看起来和以前完全一致。
	public static inline var ART_BPM:Float = 105.0;
	public static inline var ART_CROCHET:Float = 60000.0 / 105.0;         // 一拍 ≈ 571.43 ms
	public static inline var ART_STEP:Float = 60000.0 / 105.0 / 4.0;      // 十六分 ≈ 142.86 ms
	public static inline var ART_CONFIRM_SEC:Float = 60000.0 / 105.0 / 4.0 * 1.25 / 1000.0; // 箭头 confirm 时长（秒）
	// v203：艺术字限速改成「每秒最多 FPS 次」—— 开限速时每帧最多弹一次。
	// fps=60 等价原来的 16.667ms（60 次/秒），fps=240 就放宽到 4.17ms。
	private static inline function spArtIntervalMs():Float
	{
		var f:Float = FlxG.drawFramerate;
		if (f < 1) f = 60;
		return 1000.0 / f;
	}
	private static inline var SP_JUMP_BUDGET:Int = 200000000;   // 跳读预算硬上限（v205：200 万 → 2 亿，实际值由设置项「跳读每帧预算」决定）
	private static inline var SP_PROBE_EVERY:Int = 120;        // 逐帧探针：每 120 帧写一条日志
	public var totalNotesHit:Float = 0.0;

	public var showCombo:Bool = false;
	public var showComboNum:Bool = true;
	public var showRating:Bool = true;

	// Stores Ratings and Combo Sprites in a group
	public var comboGroup:FlxSpriteGroup;
	// Stores HUD Objects in a Group
	public var uiGroup:FlxSpriteGroup;
	// Stores Note Objects in a Group
	public var noteGroup:FlxTypedGroup<FlxBasic>;

	private function cachePopUpScore()
	{
		var uiPrefix:String = '';
		var uiSuffix:String = '';
		if (stageUI != "normal")
		{
			uiPrefix = '${stageUI}UI/';
			if (PlayState.isPixelStage) uiSuffix = '-pixel';
		}

		for (rating in ratingsData)
			Paths.image(uiPrefix + rating.image + uiSuffix);
		for (i in 0...10)
			Paths.image(uiPrefix + 'num' + i + uiSuffix);
	}

	private function popUpScore(note:Note = null, artOnly:Bool = false, comboOnly:Bool = false, dispCombo:Null<Int> = null):Void
	{
		// ===== Optimization Pack: bot 下偏移固定 0（显示 Sick），不做差值计算 =====
		var noteDiff:Float = 0;
		if (!cpuControlled)
			noteDiff = Math.abs(note.strumTime - Conductor.songPosition + ClientPrefs.data.ratingOffset);
		vocals.volume = 1;

		// ===== Perfect 判定：走 Rating 表（perfectWindow 默认 15ms）=====

		if (!ClientPrefs.data.comboStacking && comboGroup.members.length > 0) {
			for (spr in comboGroup) {
				spr.destroy();
				comboGroup.remove(spr);
			}
		}

		var placement:Float = FlxG.width * 0.35;
		var rating:FlxSprite = new FlxSprite();
		var score:Int = 350;

		//tryna do MS based judgment due to popular demand
		// ===== Optimization Pack: bot 下不做误差计量，直接给 Sick（偏移 0）=====
		var daRating:Rating;
		if (cpuControlled && ratingsData.length > 0)
			daRating = Conductor.judgeNote(ratingsData, 0); // bot 也吃判定：偏移 0 天然落 Perfect
		else
			daRating = Conductor.judgeNote(ratingsData, noteDiff / playbackRate);

		// 超级性能模式弹图时只负责画面，账已经在时间轴上批量记过
		if (!artOnly)
		{
		// v310：假物量倍率（没有假物量时恒 1）
		var v310Mul:Int = (note != null && note.noteMul > 0) ? note.noteMul : 1;
		totalNotesHit += daRating.ratingMod;
		note.ratingMod = daRating.ratingMod;
		if(!note.ratingDisabled) daRating.hits++;
		note.rating = daRating.name;
		score = daRating.score;
		if (daRating.name == 'perfect' && note != null && !note.ratingDisabled) perfects += v310Mul;

		// v199：普通模式喷溅总开关（关掉后自己侧、对手侧都不出）
		// v201：喷溅要落在该音符所属的那一侧（oppChartPlay 时玩家打的对手谱面音符在左边那组箭头上）
		if(ClientPrefs.data.splashFx && daRating.noteSplash && !note.noteSplashData.disabled)
			spawnNoteSplashOnNote(note, isOppLane(note));

		songNotes += v310Mul;
		if(!practiceMode) { // bot 也计入分数，否则 bot 模式永远 0
			if(!note.ratingDisabled)
			{
				songHits += v310Mul;
				totalPlayed += v310Mul;
				// ===== Optimization Pack: 结算/HUD 节流（开关 throttleSettle）=====
				// 开：只标脏，由 update() 每 33ms 统一刷一次（省掉每颗的 4 次 setOnScripts + 文本拼接）
				// 关：每颗都立刻 RecalculateRating，行为和原版一致（最精确，也最费）
				if (ClientPrefs.data.throttleSettle)
					hudDirty = true;
				else
					RecalculateRating(false);
			}
			recalcSongScore();
		}
		}

		// 判定图与连击字都关掉时，跳过整段弹图创建（高 NPS 下省掉大头）
		if (!ClientPrefs.data.showRatingPopup && !ClientPrefs.data.showComboText) return;

		var uiPrefix:String = "";
		var uiSuffix:String = '';
		var antialias:Bool = ClientPrefs.data.antialiasing;

		if (stageUI != "normal")
		{
			uiPrefix = '${stageUI}UI/';
			if (PlayState.isPixelStage) uiSuffix = '-pixel';
			antialias = !isPixelStage;
		}

		// comboOnly：只有对手侧音符时，只弹连击数字，不弹评级图标
		if (!comboOnly)
		{
			rating.loadGraphic(Paths.image(uiPrefix + daRating.image + uiSuffix));
			rating.screenCenter();
			rating.x = placement - 40;
			rating.y -= 60;
			rating.acceleration.y = 550 * playbackRate * playbackRate;
			rating.velocity.y -= FlxG.random.int(140, 175) * playbackRate;
			rating.velocity.x -= FlxG.random.int(0, 10) * playbackRate;
			rating.visible = (!ClientPrefs.data.hideHud && showRating && ClientPrefs.data.showRatingPopup);
			rating.x += ClientPrefs.data.comboOffset[0];
			rating.y -= ClientPrefs.data.comboOffset[1];
			rating.antialiasing = antialias;
		}

		var comboSpr:FlxSprite = new FlxSprite().loadGraphic(Paths.image(uiPrefix + 'combo' + uiSuffix));
		comboSpr.screenCenter();
		comboSpr.x = placement;
		comboSpr.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
		comboSpr.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
		comboSpr.visible = (!ClientPrefs.data.hideHud && showCombo && ClientPrefs.data.showComboText);
		comboSpr.x += ClientPrefs.data.comboOffset[0];
		comboSpr.y -= ClientPrefs.data.comboOffset[1];
		comboSpr.antialiasing = antialias;
		comboSpr.y += 60;
		comboSpr.velocity.x += FlxG.random.int(1, 10) * playbackRate;
		if (!comboOnly) comboGroup.add(rating);

		if (!PlayState.isPixelStage)
		{
			if (!comboOnly) rating.setGraphicSize(Std.int(rating.width * 0.7));
			comboSpr.setGraphicSize(Std.int(comboSpr.width * 0.7));
		}
		else
		{
			if (!comboOnly) rating.setGraphicSize(Std.int(rating.width * daPixelZoom * 0.85));
			comboSpr.setGraphicSize(Std.int(comboSpr.width * daPixelZoom * 0.85));
		}

		comboSpr.updateHitbox();
		if (!comboOnly) rating.updateHitbox();

		var seperatedScore:Array<Int> = [];

		// ===== Optimization Pack: 连击数字按实际位数画，不补前导零、不封顶 9999 =====
		// dispCombo：只改「弹出来的数字」，不动真实 combo（自动播放+连击含对手物量时用 自己+对方 的物量）
		var shownCombo:Float = (dispCombo != null) ? dispCombo : combo;
		var comboVal:Int = Std.int(shownCombo < 0 ? -shownCombo : shownCombo);
		var comboStr:String = Std.string(comboVal);
		for (ci in 0...comboStr.length)
		{
			var digit:Null<Int> = Std.parseInt(comboStr.charAt(ci));
			if (digit != null) seperatedScore.push(digit);
		}
		if (seperatedScore.length < 1) seperatedScore.push(0);

		// 居中：整串数字以 x=0 为轴线平均摊开
		var startOff:Float = -43 * (seperatedScore.length - 1) * 0.5;

		var daLoop:Int = 0;
		var xThing:Float = 0;
		if (showCombo)
			comboGroup.add(comboSpr);

		for (i in seperatedScore)
		{
			var numScore:FlxSprite = new FlxSprite().loadGraphic(Paths.image(uiPrefix + 'num' + Std.int(i) + uiSuffix));
			numScore.screenCenter();
			numScore.x = placement + (43 * daLoop) + startOff + ClientPrefs.data.comboOffset[2];
			numScore.y += 80 - ClientPrefs.data.comboOffset[3];

			if (!PlayState.isPixelStage) numScore.setGraphicSize(Std.int(numScore.width * 0.5));
			else numScore.setGraphicSize(Std.int(numScore.width * daPixelZoom));
			numScore.updateHitbox();

			numScore.acceleration.y = FlxG.random.int(200, 300) * playbackRate * playbackRate;
			numScore.velocity.y -= FlxG.random.int(140, 160) * playbackRate;
			numScore.velocity.x = FlxG.random.float(-5, 5) * playbackRate;
			numScore.visible = !ClientPrefs.data.hideHud && ClientPrefs.data.showComboText;
			numScore.antialiasing = antialias;

			//if (combo >= 10 || combo == 0)
			if(showComboNum)
				comboGroup.add(numScore);

			FlxTween.tween(numScore, {alpha: 0}, 0.2 / playbackRate, {
				onComplete: function(tween:FlxTween)
				{
					numScore.destroy();
				},
				startDelay: ART_CROCHET * 0.002 / playbackRate
			});

			daLoop++;
			if(numScore.x > xThing) xThing = numScore.x;
		}
		comboSpr.x = xThing + 50;
		FlxTween.tween(rating, {alpha: 0}, 0.2 / playbackRate, {
			startDelay: ART_CROCHET * 0.001 / playbackRate
		});

		FlxTween.tween(comboSpr, {alpha: 0}, 0.2 / playbackRate, {
			onComplete: function(tween:FlxTween)
			{
				comboSpr.destroy();
				rating.destroy();
			},
			startDelay: ART_CROCHET * 0.002 / playbackRate
		});
	}

	public var strumsBlocked:Array<Bool> = [];
	private function onKeyPress(event:KeyboardEvent):Void
	{

		var eventKey:FlxKey = event.keyCode;
		var key:Int = getKeyFromEvent(keysArray, eventKey);

		if (!controls.controllerMode)
		{
			#if debug
			//Prevents crash specifically on debug without needing to try catch shit
			@:privateAccess if (!FlxG.keys._keyListMap.exists(eventKey)) return;
			#end

			if(FlxG.keys.checkStatus(eventKey, JUST_PRESSED)) keyPressed(key);
		}
	}

	private function keyPressed(key:Int)
	{
		if(cpuControlled || paused || inCutscene || key < 0 || key >= playerStrums.length || !generatedMusic || endingSong || boyfriend.stunned) return;

		var ret:Dynamic = callOnScripts('onKeyPressPre', [key]);
		if(ret == LuaUtils.Function_Stop) return;

		// more accurate hit time for the ratings?
		var lastTime:Float = Conductor.songPosition;
		if(Conductor.songPosition >= 0) Conductor.songPosition = FlxG.sound.music.time;

		// obtain notes that the player can hit
		var plrInputNotes:Array<Note> = notes.members.filter(function(n:Note):Bool {
			var canHit:Bool = !strumsBlocked[n.noteData] && n.canBeHit && n.mustPress && !n.tooLate && !n.wasGoodHit && !n.blockHit;
			return n != null && canHit && !n.isSustainNote && n.noteData == key;
		});
		plrInputNotes.sort(sortHitNotes);

		var shouldMiss:Bool = !ClientPrefs.data.ghostTapping;

		if (plrInputNotes.length != 0) { // slightly faster than doing `> 0` lol
			var funnyNote:Note = plrInputNotes[0]; // front note

			if (plrInputNotes.length > 1) {
				var doubleNote:Note = plrInputNotes[1];

				if (doubleNote.noteData == funnyNote.noteData) {
					// if the note has a 0ms distance (is on top of the current note), kill it
					if (isOppLane(doubleNote) == isOppLane(funnyNote) && Math.abs(doubleNote.strumTime - funnyNote.strumTime) < 1.0)
						invalidateNote(doubleNote);
					else if (doubleNote.strumTime < funnyNote.strumTime)
					{
						// replace the note if its ahead of time (or at least ensure "doubleNote" is ahead)
						funnyNote = doubleNote;
					}
				}
			}
			var v250LenBefore:Int = v250HitExpire.length;
			var v252Before:Int = v252Hits;
			goodNoteHit(funnyNote);
			// v251：普通模式手打的命中记录改为在「按键确认命中」处兜底记入：
			// goodNoteHit 内部若已记（长度变化）则不重复；没记上（例如内部条件未走 / 长条外异常提前返回）就在这里补记。
			if (!cpuControlled && !(ClientPrefs.data.superPerf && ChartCache.active)
				&& !funnyNote.isSustainNote && funnyNote.wasGoodHit && !funnyNote.hitCausesMiss
				&& v250HitExpire.length == v250LenBefore)
				v250HitExpire.push(Conductor.songPosition + 1000.0);
			// v252：击中的Note 计数兜底 —— goodNoteHit 里没加上就这里补
			if (!funnyNote.isSustainNote && funnyNote.wasGoodHit && !funnyNote.hitCausesMiss && v252Hits == v252Before)
				v252Hits += (funnyNote.noteMul > 0 ? funnyNote.noteMul : 1);   // v310：假物量
		}
		else if(shouldMiss)
		{
			callOnScripts('onGhostTap', [key]);
			noteMissPress(key);
		}

		// Needed for the  "Just the Two of Us" achievement.
		//									- Shadow Mario
		if(!keysPressed.contains(key)) keysPressed.push(key);

		//more accurate hit time for the ratings? part 2 (Now that the calculations are done, go back to the time it was before for not causing a note stutter)
		Conductor.songPosition = lastTime;

		var spr:StrumNote = playerStrums.members[key];
		if(strumsBlocked[key] != true && spr != null && spr.animation.curAnim.name != 'confirm')
		{
			spr.playAnim('pressed');
			spr.resetAnim = 0;
		}
		callOnScripts('onKeyPress', [key]);
	}

	public static function sortHitNotes(a:Note, b:Note):Int
	{
		if (a.lowPriority && !b.lowPriority)
			return 1;
		else if (!a.lowPriority && b.lowPriority)
			return -1;

		return FlxSort.byValues(FlxSort.ASCENDING, a.strumTime, b.strumTime);
	}

	private function onKeyRelease(event:KeyboardEvent):Void
	{
		var eventKey:FlxKey = event.keyCode;
		var key:Int = getKeyFromEvent(keysArray, eventKey);
		if(!controls.controllerMode && key > -1) keyReleased(key);
	}

	private function keyReleased(key:Int)
	{
		if(cpuControlled || !startedCountdown || paused || key < 0 || key >= playerStrums.length) return;

		var ret:Dynamic = callOnScripts('onKeyReleasePre', [key]);
		if(ret == LuaUtils.Function_Stop) return;

		var spr:StrumNote = playerStrums.members[key];
		if(spr != null)
		{
			spr.playAnim('static');
			spr.resetAnim = 0;
		}
		callOnScripts('onKeyRelease', [key]);
	}

	public static function getKeyFromEvent(arr:Array<String>, key:FlxKey):Int
	{
		if(key != NONE)
		{
			for (i in 0...arr.length)
			{
				var note:Array<FlxKey> = Controls.instance.keyboardBinds[arr[i]];
				for (noteKey in note)
					if(key == noteKey)
						return i;
			}
		}
		return -1;
	}

	/**
	 * 移植自 JSE 1.52.0（FNF-JS-Engine）`updateNote` 里的 botplay 分支，按 0.7.3 的结构改写：
	 *  1) 判定条件只剩「到点 + 不是 ignoreNote」，没有窗口、没有 canBeHit（不会因掉帧漏打）；
	 *  2) 角色动作每 lane 每帧最多播一次（JSE 用 strumsHit 做同样的去重），长条段只续 holdTimer，
	 *     不重播 sing 动画 —— 这是 JSE 万级物量下不崩的关键；
	 *  3) 判定线的「按一下 / 按住」也是每 lane 每帧一次，长条按住时用 stepCrochet 续时；
	 *  4) 不调 goodNoteHit：省掉每颗 note 的 indexOf + 两条 lua 回调 + 打击音。
	 */
	public function botLiteHit():Void
	{
		var songPos:Float = Conductor.songPosition - ClientPrefs.data.noteOffset;
		var cnt:Int = notes.length;
		if (cnt < 1) return;

		var botLaneN:Int = MultiK.laneCount();
		var lanePress:Array<Bool> = [for (k in 0...botLaneN) false];
		var laneAnim:Array<Bool> = [for (k in 0...botLaneN) false];
		var lanePressO:Array<Bool> = [for (k in 0...botLaneN) false];  // 对手侧（游玩对手谱面）
		var laneAnimO:Array<Bool> = [for (k in 0...botLaneN) false];
		var addHealth:Float = 0;
		var anyHit:Bool = false;

		// ===== 结算分帧：每帧最多结算 SETTLE 颗，剩下的留给下一帧 =====
		// 高物量下一帧可能有几千颗同时到点，一次性全判会直接把这一帧的时间吃掉，
		// 表现为规律性掉帧。这里给每帧一个预算，超了就收工，欠的账下一帧接着还。
		var settle:Int = Std.int(240 * (FlxG.elapsed * 60));   // 60fps 一帧 = 240 颗
		if (settle < 60) settle = 60;
		if (settle > 1200) settle = 1200;
		var doneCount:Int = 0;

		var i:Int = 0;
		while (i < notes.length && doneCount < settle)
		{
			var n:Note = notes.members[i];
			if (n == null) { i++; continue; }
			if (!n.mustPress || n.wasGoodHit || n.ignoreNote || n.strumTime > songPos + 1) { i++; continue; }

			var lane:Int = n.noteData >= 0 && n.noteData < botLaneN ? n.noteData : -1;
			var hh:Float = n.hitHealth;
			if (hh < 0.023) hh = 0.023;
			addHealth += hh * healthGain;

			if (n.isSustainNote)
			{
				// 长条段：只标已打（draw 里的 clipToStrumNote 会逐段吃掉），
				// 角色只续 holdTimer，不重播动画；lane 记一个「按住中」。
				n.wasGoodHit = true;
				anyHit = true;
				if (lane >= 0)
				{
					if (isOppLane(n))
					{
						lanePressO[lane] = true;
						if (!laneAnimO[lane] && dad != null)
						{
							dad.holdTimer = 0;
							laneAnimO[lane] = true;
						}
					}
					else
					{
						lanePress[lane] = true;
						if (!laneAnim[lane] && boyfriend != null)
						{
							boyfriend.holdTimer = 0;
							laneAnim[lane] = true;
						}
					}
				}
				doneCount++;
				i++;
				continue;
			}

			n.wasGoodHit = true;
			anyHit = true;
			var oppB:Bool = isOppLane(n);
			if (lane >= 0) { if (oppB) lanePressO[lane] = true; else lanePress[lane] = true; }

			var singer:Character = oppB ? dad : boyfriend;
			var singerAnim:Bool = oppB ? (lane >= 0 && !laneAnimO[lane]) : (lane >= 0 && !laneAnim[lane]);
			if (!n.noAnimation && singer != null && singerAnim)
			{
				if (oppB) laneAnimO[lane] = true; else laneAnim[lane] = true;
				var animToPlay:String = singAnimations[MultiK.singDir(lane)];
				var animSuffix:String = n.animSuffix == null ? '' : n.animSuffix;

				if (n.noteType == 'Hey!' && singer.animOffsets.exists('hey'))
				{
					singer.playAnim('hey', true);
					singer.specialAnim = true;
					singer.heyTimer = 0.6;
				}
				else if ((n.noteType == 'GF Sing' || n.gfNote) && gf != null)
				{
					gf.playAnim(animToPlay, true);
					gf.holdTimer = 0;
				}
				else
				{
					singer.playAnim(animToPlay + animSuffix, true);
					singer.holdTimer = 0;
				}
			}

			// v293：更好的长条特效 —— botplay 走的是本函数（JSE 式轻量结算），
			// 完全不经过 goodNoteHit，所以长条头命中时没人点火，表现就是「开 botplay 没有长条特效」。
			// 这里补一处：长条头到点就起一条持续喷溅，跟着箭头一直撑到尾巴。
			if (ClientPrefs.data.spBetterHoldSplash && n.sustainLength > 0 && lane >= 0
				&& (n.noteSplashData == null || !n.noteSplashData.disabled))
			{
				var hsAuto:StrumNote = (oppB ? opponentStrums : playerStrums).members[lane];
				if (hsAuto != null)
					startHoldSplash(hsAuto, (oppB ? MultiK.laneCount() : 0) + lane, Conductor.songPosition + n.sustainLength);
			}

			// 判定艺术字 + 连击艺术字（bot 固定 Perfect）
			combo++;
			if (combo > maxComboSeen) maxComboSeen = combo;
			// v247：普通模式 botplay + 「连击含对手物量」：我方物量弹出的数字也用 自己连击 + 对方物量，
			// 与对手物量的弹出（opponentNoteHit）口径一致，不再出现「自己弹纯连击、对方弹总和」来回跳
			popUpScore(n, false, false, (cpuControlled && ClientPrefs.data.comboWithOpponent) ? (combo + oppHits) : null);

			invalidateNote(n);   // 会从 notes 里 splice 掉，索引 i 保持在原位
			doneCount++;
		}

		if (!anyHit) return;

		if (addHealth > 0)
		{
			var h:Float = health + addHealth;
			if (h > 2) h = 2;
			health = h;
		}
		vocals.volume = 1;

		var holdTime:Float = ART_CONFIRM_SEC / playbackRate;
		for (l in 0...botLaneN)
		{
			if (!lanePress[l]) continue;
			var spr:StrumNote = playerStrums.members[l];
			if (spr == null) continue;
			spr.playAnim('confirm', true);
			spr.resetAnim = holdTime;
		}
		for (l in 0...botLaneN)   // 对手侧同样点亮
		{
			if (!lanePressO[l]) continue;
			var sprO:StrumNote = opponentStrums.members[l];
			if (sprO == null) continue;
			sprO.playAnim('confirm', true);
			sprO.resetAnim = holdTime;
		}
	}

	/**
	 * v274：对方箭头的「我方 botplay」结算方式（仅普通模式，超性路径不走这里）。
	 *
	 * 对着 botLiteHit 抄的同一套思路，只是这次伺候的是 `!mustPress` 那一侧：
	 *  1) 角色动作每 lane 每帧最多播一次，长条只续 holdTimer 不重播 —— 高 NPS 下不再每颗打断一次动作；
	 *  2) 判定线点亮照做，但不再每颗都去 notes.members.indexOf(note)（那是 O(n)，万级物量下是平方级开销）；
	 *  3) 不调 lua / hscript 的 opponentNoteHitPre / opponentNoteHit，省掉每颗两次脚本派发；
	 *  4) 喷溅、物量统计、连击数字、hitByOpponent 标记全部按原口径保留。
	 */
	public function oppLiteHitNote(note:Note):Void
	{
		if (note == null) return;

		if (!note.isSustainNote) oppHits += (note.noteMul > 0 ? note.noteMul : 1);   // v310：假物量

		if (songName != 'tutorial')
			camZooming = true;

		var selfAutoN:Bool = isSelfLane(note);
		var autoChar:Character = selfAutoN ? boyfriend : dad;

		if (note.noteType == 'Hey!' && autoChar != null && autoChar.animOffsets.exists('hey'))
		{
			autoChar.playAnim('hey', true);
			autoChar.specialAnim = true;
			autoChar.heyTimer = 0.6;
		}
		else if (!note.noAnimation && autoChar != null)
		{
			var lane:Int = Std.int(Math.abs(Math.min(MultiK.laneCount() - 1, note.noteData)));
			var laneBit:Int = 1 << lane;
			if (oppLiteFrameSeen != animFrameNo) { oppLiteFrameSeen = animFrameNo; oppLiteLanes = 0; }

			if (note.isSustainNote)
			{
				// 长条段：只续住动作，不重播 sing
				if ((oppLiteLanes & laneBit) == 0)
				{
					oppLiteLanes |= laneBit;
					autoChar.holdTimer = 0;
				}
			}
			else if ((oppLiteLanes & laneBit) == 0)
			{
				// 每 lane 每帧只播一次，JSE / botLiteHit 的同款去重
				oppLiteLanes |= laneBit;
				var altAnim:String = note.animSuffix;
				if (SONG.notes[curSection] != null)
					if (SONG.notes[curSection].altAnim && !SONG.notes[curSection].gfSection)
						altAnim = '-alt';

				var animToPlay:String = singAnimations[MultiK.singDir(note.noteData)] + altAnim;
				if (note.gfNote && gf != null)
				{
					gf.playAnim(animToPlay, true);
					gf.holdTimer = 0;
				}
				else
				{
					autoChar.playAnim(animToPlay, true);
					autoChar.holdTimer = 0;
				}
			}
		}

		if (opponentVocals.length <= 0 && vocals != null) vocals.volume = 1;
		strumPlayAnim(!selfAutoN, Std.int(Math.abs(note.noteData)), ART_CONFIRM_SEC / playbackRate);
		note.hitByOpponent = true;

		// 喷溅按原口径保留（受「打击特效」开关控制，长条不出）
		if (ClientPrefs.data.splashFx && !note.isSustainNote && note.noteSplashData != null && !note.noteSplashData.disabled)
			spawnNoteSplashOnNote(note, !selfAutoN);

		// v293：更好的长条特效 —— 普通模式下对手音符走的是本函数（v274 的轻量结算），
		// 不会进 opponentNoteHit，所以对手长条一直没有喷溅。这里按同样的口径补上。
		if (!note.isSustainNote && ClientPrefs.data.spBetterHoldSplash && note.sustainLength > 0
			&& (note.noteSplashData == null || !note.noteSplashData.disabled))
		{
			var hLaneO:Int = Std.int(Math.abs(note.noteData)) % MultiK.laneCount();
			var hStrumO:StrumNote = (!selfAutoN ? opponentStrums : playerStrums).members[hLaneO];
			if (hStrumO != null)
				startHoldSplash(hStrumO, (!selfAutoN ? MultiK.laneCount() : 0) + hLaneO, Conductor.songPosition + note.sustainLength);
		}

		// v244 口径不变：普通模式 botplay + 「连击含对手物量」时才弹数字
		if (!note.isSustainNote && cpuControlled && ClientPrefs.data.comboWithOpponent && ClientPrefs.data.showComboText)
			popUpScore(note, true, true, combo + oppHits);

		if (!note.isSustainNote) invalidateNote(note);
	}

	// Hold notes
	private function keysCheck():Void
	{
		// v321：多 K —— 键位方案 / 列数可能在暂停菜单里被改过，过期就重注册并重建键位表
		if (MultiK.on())
		{
			MultiK.refreshBinds();
			if (keysArray.length != MultiK.laneCount()) keysArray = MultiK.laneBinds();
		}

		// HOLDING
		var holdArray:Array<Bool> = [];
		var pressArray:Array<Bool> = [];
		var releaseArray:Array<Bool> = [];
		for (key in keysArray)
		{
			holdArray.push(controls.pressed(key));
			if(controls.controllerMode)
			{
				pressArray.push(controls.justPressed(key));
				releaseArray.push(controls.justReleased(key));
			}
		}

		// TO DO: Find a better way to handle controller inputs, this should work for now
		if(controls.controllerMode && pressArray.contains(true))
			for (i in 0...pressArray.length)
				if(pressArray[i] && strumsBlocked[i] != true)
					keyPressed(i);

		if (startedCountdown && !inCutscene && !boyfriend.stunned && generatedMusic)
		{
			if (notes.length > 0) {
				for (n in notes) { // I can't do a filter here, that's kinda awesome
					var canHit:Bool = (n != null && !strumsBlocked[n.noteData] && n.canBeHit
						&& n.mustPress && !n.tooLate && !n.wasGoodHit && !n.blockHit);

					if (guitarHeroSustains)
						canHit = canHit && n.parent != null && n.parent.wasGoodHit;

					if (canHit && n.isSustainNote) {
						var released:Bool = !holdArray[n.noteData];

						if (!released)
							goodNoteHit(n);
					}
				}
			}

			if (!holdArray.contains(true) || endingSong)
				playerDance();

			#if ACHIEVEMENTS_ALLOWED
			else checkForAchievement(['oversinging']);
			#end
		}

		// TO DO: Find a better way to handle controller inputs, this should work for now
		if((controls.controllerMode || strumsBlocked.contains(true)) && releaseArray.contains(true))
			for (i in 0...releaseArray.length)
				if(releaseArray[i] || strumsBlocked[i] == true)
					keyReleased(i);
	}

	function noteMiss(daNote:Note):Void { //You didn't hit the key and let it go offscreen, also used by Hurt Notes
		//Dupe note remove
		notes.forEachAlive(function(note:Note) {
			if (daNote != note && daNote.mustPress && isOppLane(daNote) == isOppLane(note) && daNote.noteData == note.noteData && daNote.isSustainNote == note.isSustainNote && Math.abs(daNote.strumTime - note.strumTime) < 1)
				invalidateNote(note);
		});

		noteMissCommon(daNote.noteData, daNote);
		var result:Dynamic = callOnLuas('noteMiss', [notes.members.indexOf(daNote), daNote.noteData, daNote.noteType, daNote.isSustainNote]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) callOnHScript('noteMiss', [daNote]);
	}

	function noteMissPress(direction:Int = 1):Void //You pressed a key when there was no notes to press for this key
	{
		if(ClientPrefs.data.ghostTapping) return; //fuck it

		noteMissCommon(direction);
		FlxG.sound.play(Paths.soundRandom('missnote', 1, 3), FlxG.random.float(0.1, 0.2));
		callOnScripts('noteMissPress', [direction]);
	}

	function noteMissCommon(direction:Int, note:Note = null)
	{
		// score and data
		var subtract:Float = 0.05;
		if(note != null) subtract = note.missHealth;

		// GUITAR HERO SUSTAIN CHECK LOL!!!!
		if (note != null && guitarHeroSustains && note.parent == null) {
			if(note.tail.length > 0) {
				note.alpha = 0.35;
				for(childNote in note.tail) {
					childNote.alpha = note.alpha;
					childNote.missed = true;
					childNote.canBeHit = false;
					childNote.ignoreNote = true;
					childNote.tooLate = true;
				}
				note.missed = true;
				note.canBeHit = false;

				//subtract += 0.385; // you take more damage if playing with this gameplay changer enabled.
				// i mean its fair :p -Crow
				subtract *= note.tail.length + 1;
				// i think it would be fair if damage multiplied based on how long the sustain is -Tahir
			}

			if (note.missed)
				return;
		}
		if (note != null && guitarHeroSustains && note.parent != null && note.isSustainNote) {
			if (note.missed)
				return;

			var parentNote:Note = note.parent;
			if (parentNote.wasGoodHit && parentNote.tail.length > 0) {
				for (child in parentNote.tail) if (child != note) {
					child.missed = true;
					child.canBeHit = false;
					child.ignoreNote = true;
					child.tooLate = true;
				}
			}
		}

		if(instakillOnMiss)
		{
			vocals.volume = 0;
			opponentVocals.volume = 0;
			doDeathCheck(true);
		}

		var lastCombo:Int = combo;
		combo = 0;

		health -= subtract * healthLoss;
		if(!endingSong) songMisses++;
		totalPlayed += ((note != null && note.noteMul > 0) ? note.noteMul : 1);   // v310：假物量分母对齐
		if(!practiceMode) recalcSongScore();
		RecalculateRating(true);

		// play character anims
		var char:Character = boyfriend;
		if((note != null && note.gfNote) || (SONG.notes[curSection] != null && SONG.notes[curSection].gfSection)) char = gf;

		if(char != null && (note == null || !note.noMissAnimation) && char.hasMissAnimations)
		{
			var suffix:String = '';
			if(note != null) suffix = note.animSuffix;

			var animToPlay:String = singAnimations[MultiK.singDir(direction)] + 'miss' + suffix;
			char.playAnim(animToPlay, true);

			if(char != gf && lastCombo > 5 && gf != null && gf.animOffsets.exists('sad'))
			{
				gf.playAnim('sad');
				gf.specialAnim = true;
			}
		}
		vocals.volume = 0;
	}

	function opponentNoteHit(note:Note):Void
	{
		// v212：非游玩方也要统计物量（只用于显示，不进成绩）。以前开对手谱面时这侧直接不计，HUD 一直是 0。
		if (!note.isSustainNote) oppHits += (note.noteMul > 0 ? note.noteMul : 1);   // v310：假物量

		var result:Dynamic = callOnLuas('opponentNoteHitPre', [notes.members.indexOf(note), Math.abs(note.noteData), note.noteType, note.isSustainNote]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) callOnHScript('opponentNoteHitPre', [note]);

		if (songName != 'tutorial')
			camZooming = true;

		var selfAutoN:Bool = isSelfLane(note);
		var autoChar:Character = selfAutoN ? boyfriend : dad;
		if(note.noteType == 'Hey!' && autoChar.animOffsets.exists('hey')) {
			autoChar.playAnim('hey', true);
			autoChar.specialAnim = true;
			autoChar.heyTimer = 0.6;
		} else if(!note.noAnimation) {
			var altAnim:String = note.animSuffix;

			if (SONG.notes[curSection] != null)
				if (SONG.notes[curSection].altAnim && !SONG.notes[curSection].gfSection)
					altAnim = '-alt';

			var char:Character = autoChar;
			var animToPlay:String = singAnimations[MultiK.singDir(note.noteData)] + altAnim;
			if(note.gfNote) char = gf;

			if(char != null)
			{
				// v212：对齐我方 botplay 的吞咽方式 —— 每 lane 每帧最多播一次，
				// 长条只续 holdTimer 不重播动画。低 NPS 下没有区别，高 NPS 下不再每颗都打断一次动作。
				var lane:Int = Std.int(Math.abs(Math.min(MultiK.laneCount() - 1, note.noteData)));
				if (animFrameSeen != animFrameNo) { animFrameSeen = animFrameNo; animLanesBusy = 0; }
				var laneBit:Int = 1 << lane;
				if (note.isSustainNote)
				{
					char.holdTimer = 0;
				}
				else if ((animLanesBusy & laneBit) == 0)
				{
					animLanesBusy |= laneBit;
					char.playAnim(animToPlay, true);
					char.holdTimer = 0;
				}
			}
		}

		if(opponentVocals.length <= 0) vocals.volume = 1;
		strumPlayAnim(!selfAutoN, Std.int(Math.abs(note.noteData)), ART_CONFIRM_SEC / playbackRate);
		note.hitByOpponent = true;

		// v199：对手命中也有喷溅，位置落在该音符所属的那一侧箭头上（长条不出）
		if (ClientPrefs.data.splashFx && !note.isSustainNote && !note.noteSplashData.disabled)
			spawnNoteSplashOnNote(note, !selfAutoN);
		
		var result:Dynamic = callOnLuas('opponentNoteHit', [notes.members.indexOf(note), Math.abs(note.noteData), note.noteType, note.isSustainNote]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) callOnHScript('opponentNoteHit', [note]);

		// v244：普通模式（未开超级性能）下 botplay + 「连击含对手物量」：
		// 对手物量也弹连击数字（只弹数字，不弹评级图标），弹出来的数字 = 自己连击 + 对方物量，
		// 与超级性能模式 wantOppOnly 的口径完全一致。
		if (!note.isSustainNote && cpuControlled && ClientPrefs.data.comboWithOpponent && ClientPrefs.data.showComboText)
			popUpScore(note, true, true, combo + oppHits);

		// v277：更好的长条特效 —— 对手侧长条同理（跟随该音符所属的那一组箭头）
		if (!note.isSustainNote && ClientPrefs.data.spBetterHoldSplash
			&& note.sustainLength > 0 && !note.noteSplashData.disabled)
		{
			var hLaneO:Int = Std.int(Math.abs(note.noteData)) % MultiK.laneCount();
			var hStrumO:StrumNote = (!selfAutoN ? opponentStrums : playerStrums).members[hLaneO];
			if (hStrumO != null)
				startHoldSplash(hStrumO, (!selfAutoN ? MultiK.laneCount() : 0) + hLaneO, Conductor.songPosition + note.sustainLength);
		}

		if (!note.isSustainNote) invalidateNote(note);
	}

	public function goodNoteHit(note:Note):Void
	{
		var oppLane:Bool = isOppLane(note);
		if(note.wasGoodHit) return;
		if(cpuControlled && note.ignoreNote) return;

		var isSus:Bool = note.isSustainNote; //GET OUT OF MY HEAD, GET OUT OF MY HEAD, GET OUT OF MY HEAD
		var leData:Int = Math.round(Math.abs(note.noteData));
		var leType:String = note.noteType;

		var result:Dynamic = callOnLuas('goodNoteHitPre', [notes.members.indexOf(note), leData, leType, isSus]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) callOnHScript('goodNoteHitPre', [note]);

		note.wasGoodHit = true;

		if (ClientPrefs.data.hitsoundVolume > 0 && !note.hitsoundDisabled)
			FlxG.sound.play(Paths.sound(note.hitsound), ClientPrefs.data.hitsoundVolume);

		if(note.hitCausesMiss) {
			if(!note.noMissAnimation) {
				switch(note.noteType) {
					case 'Hurt Note': //Hurt note
						if(boyfriend.animOffsets.exists('hurt')) {
							boyfriend.playAnim('hurt', true);
							boyfriend.specialAnim = true;
						}
				}
			}

			noteMiss(note);
			if(ClientPrefs.data.splashFx && !note.noteSplashData.disabled && !note.isSustainNote) spawnNoteSplashOnNote(note);
			if(!note.isSustainNote) invalidateNote(note);
			return;
		}

		// v252：真的打中了（不是 Hurt Note / 不是长条段）就记一笔我方击中数
		if (!note.isSustainNote) v252Hits += (note.noteMul > 0 ? note.noteMul : 1);   // v310：假物量

		if(!note.noAnimation) {
			var animToPlay:String = singAnimations[MultiK.singDir(note.noteData)];

			var char:Character = oppLane ? dad : boyfriend;
			var animCheck:String = 'hey';
			if(note.gfNote)
			{
				char = gf;
				animCheck = 'cheer';
			}

			if(char != null)
			{
				char.playAnim(animToPlay + note.animSuffix, true);
				char.holdTimer = 0;

				if(note.noteType == 'Hey!') {
					if(char.animOffsets.exists(animCheck)) {
						char.playAnim(animCheck, true);
						char.specialAnim = true;
						char.heyTimer = 0.6;
					}
				}
			}
		}

		if(!cpuControlled)
		{
			var spr = (oppLane ? opponentStrums : playerStrums).members[note.noteData];
			if(spr != null)
			{
				spr.playAnim('confirm', true);
				// v193：对手侧箭头没有 keyReleased 帮忙复位，必须自己给 resetAnim，否则 confirm 动画会停在最后一帧不回落
				if (oppLane) spr.resetAnim = ART_CONFIRM_SEC / playbackRate;
			}
		}
		else strumPlayAnim(oppLane, Std.int(Math.abs(note.noteData)), ART_CONFIRM_SEC / playbackRate);
		vocals.volume = 1;

		if (!note.isSustainNote)
		{
			combo++;
			// v250：普通模式手打我方的精准 NPS 记录（仅普通模式手打，列表存 歌曲时间 + 1000ms）
			if (!cpuControlled && !(ClientPrefs.data.superPerf && ChartCache.active))
				v250HitExpire.push(Conductor.songPosition + 1000.0);
			// v247：同上（cpuControlled 走 goodNoteHit 的兜底路径也统一总和口径）
			popUpScore(note, false, false, (cpuControlled && ClientPrefs.data.comboWithOpponent) ? (combo + oppHits) : null);

			// v280 诊断：长条头命中时把判定条件落到日志（每 8 次记一条）
			if (spHoldHitDbg++ % 8 == 0)
				SustainSplash.dbg('命中长条头 susLen=' + Std.int(note.sustainLength)
					+ ' opt=' + ClientPrefs.data.spBetterHoldSplash
					+ ' noteData=' + note.noteData + ' oppLane=' + oppLane);
			// v277：更好的长条特效 —— 长条头部命中时起一条持续喷溅，跟着箭头一直到尾巴
			if (ClientPrefs.data.spBetterHoldSplash && note.sustainLength > 0)
			{
				var hLane:Int = Std.int(Math.abs(note.noteData)) % MultiK.laneCount();
				var hStrum:StrumNote = (oppLane ? opponentStrums : playerStrums).members[hLane];
				if (hStrum != null)
					startHoldSplash(hStrum, (oppLane ? MultiK.laneCount() : 0) + hLane, Conductor.songPosition + note.sustainLength);
			}
		}
		var gainHealth:Bool = true; // prevent health gain, *if* sustains are treated as a singular note
		if (guitarHeroSustains && note.isSustainNote) gainHealth = false;
		if (gainHealth) health += note.hitHealth * healthGain;

		var result:Dynamic = callOnLuas('goodNoteHit', [notes.members.indexOf(note), leData, leType, isSus]);
		if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) callOnHScript('goodNoteHit', [note]);

		if(!note.isSustainNote) invalidateNote(note);
	}

	/**
	 * v201：游戏中途切换「游玩对手谱面」时同步状态。
	 * oppChartPlay 的映射是纯取反（mustPress = 开关 ? !gottaHitNote : gottaHitNote），
	 * 所以这里把所有已生成/待生成的音符 mustPress 翻一遍，再按新口径重建归属标记表。
	 * 不开这一步的话，开关只在下一次进歌时才生效。
	 */
	public function resyncOppChartPlay():Void
	{
		var val:Bool = ClientPrefs.getGameplaySetting('opponentplay') == true;
		if (val == oppChartPlay) return;
		oppChartPlay = val;

		if (notes != null)
			for (n in notes.members)
				if (n != null && n.alive) n.mustPress = !n.mustPress;
		if (unspawnNotes != null)
			for (n in unspawnNotes)
				if (n != null) n.mustPress = !n.mustPress;

		oppLaneNotes.clear();
		selfLaneNotes.clear();
		if (!oppChartPlay) return;   // 关闭后两个表就该是空的（与 v194 生成逻辑一致）

		if (notes != null)
			for (n in notes.members)
			{
				if (n == null || !n.alive) continue;
				if (n.mustPress) oppLaneNotes.set(n, true);
				else selfLaneNotes.set(n, true);
			}
		if (unspawnNotes != null)
			for (n in unspawnNotes)
			{
				if (n == null) continue;
				if (n.mustPress) oppLaneNotes.set(n, true);
				else selfLaneNotes.set(n, true);
			}
	}

	public function invalidateNote(note:Note):Void {
		oppLaneNotes.remove(note);
		selfLaneNotes.remove(note);
		note.kill();
		notes.remove(note, true);
		note.destroy();
	}

	// v199：oppSide=true 时喷溅落在对手侧箭头组（普通模式下对手命中也会出喷溅）
	public function spawnNoteSplashOnNote(note:Note, ?oppSide:Bool = false) {
		if(note != null) {
			var grp:FlxTypedGroup<StrumNote> = oppSide ? opponentStrums : playerStrums;
			if (grp == null || grp.length < 1) return;
			// v349：多 K 下 noteData 是真实列号（对面侧是 n..2n-1），原来直接当索引用：
			// lane >= grp.length 就 return —— 于是「对面侧 / 多 K 高列」一颗喷溅都不生成。
			// 现在先按每侧列数取模归到本侧列号，再按组大小兜底，绝不因为列号越界把喷溅吞掉。
			var perSide:Int = MultiK.laneCount();
			if (perSide < 1) perSide = 4;
			var lane:Int = Std.int(Math.abs(note.noteData)) % perSide;
			if (lane >= grp.length) lane = grp.length - 1;
			if (lane < 0) lane = 0;
			var strum:StrumNote = grp.members[lane];
			if(strum != null)
				spawnNoteSplash(strum.x, strum.y, lane, note);
			else if (spSplashDbg < 10)
			{
				spSplashDbg++;
				NoteSplash.dbg('没有箭头可挂 lane=' + lane + ' noteData=' + note.noteData
					+ ' opp=' + oppSide + ' grp=' + grp.length);
			}
		}
	}

	public function spawnNoteSplash(x:Float, y:Float, data:Int, ?note:Note = null) {
		var splash:NoteSplash = grpNoteSplashes.recycle(NoteSplash);
		if (splash == null) splash = new NoteSplash(x, y);
		// v347：recycle 只递回 dead 成员，不 reset 的话 exists=false、整组喷溅一颗都不画。
		// reset 顺带把 alive/exists 拉回来（与 v279 修长条喷溅同一个坑）。
		splash.reset(x, y);
		splash.exists = true;
		splash.alive = true;
		splash.visible = true;
		splash.setupNoteSplash(x, y, data, note);
		// v349：显式绑 HUD 相机（长条喷溅一直这么干），不靠 noteGroup 继承，排除「被别的相机画到屏幕外」这种情况
		splash.cameras = [camHUD];
		// v349：图集/帧彻底拿不到时给一张实心小片，至少让人看见「有东西弹出来」，
		// 同时在日志里留一行，方便判断到底是没生成还是没画出来（临时诊断，问题定位完可删）。
		if (splash.frames == null || splash.frame == null)
		{
			NoteSplash.dbg('喷溅没有图集/帧，改用方块占位 data=' + data
				+ ' frames=' + (splash.frames == null)
				+ ' anim=' + (splash.animation != null && splash.animation.curAnim != null ? splash.animation.curAnim.name : 'null'));
			splash.makeGraphic(64, 64, 0xFFFFFFFF);
			splash.offset.set(32, 32);
			splash.setPosition(x, y);
		}
		// v198：喷溅也按 105 BPM —— 让整段动画在一个八分音符（≈285.7ms）内播完。
		// 各皮肤帧数不同，所以按实际帧数反推帧率，而不是写死 fps。
		var splashAnim = (splash.animation != null) ? splash.animation.curAnim : null;
		if (splashAnim != null && splashAnim.numFrames > 1)
		{
			var splashDur:Float = (ART_STEP * 2) / 1000;
			if (splashDur < 0.02) splashDur = 0.02;
			splashAnim.frameRate = splashAnim.numFrames / splashDur;
		}
		if (spSplashDbg < 10)
		{
			spSplashDbg++;
			NoteSplash.dbg('spawn lane=' + data + ' x=' + Std.int(x) + ' y=' + Std.int(y)
				+ ' alpha=' + splash.alpha
				+ ' anim=' + (splash.animation != null && splash.animation.curAnim != null ? splash.animation.curAnim.name : 'null')
				+ ' exists=' + splash.exists + ' vis=' + splash.visible
				+ ' scale=' + splash.scale.x
				+ ' frame=' + (splash.frame != null ? (Std.int(splash.frameWidth) + 'x' + Std.int(splash.frameHeight)) : 'null')
				+ ' cams=' + splash.cameras.length
				+ ' hud=' + FlxG.width + 'x' + FlxG.height + '@' + camHUD.zoom
				+ ' shader=' + (splash.shader != null)
				+ ' grp=' + grpNoteSplashes.length);
		}
		grpNoteSplashes.add(splash);
		// v349：保险 —— 喷溅组必须挂在 noteGroup 里且跟着 HUD 相机，否则生成了也画不出来
		if (noteGroup != null && noteGroup.members.indexOf(grpNoteSplashes) < 0)
		{
			noteGroup.add(grpNoteSplashes);
			NoteSplash.dbg('喷溅组不在 noteGroup 里，已补挂');
		}
	}

	// ===================== v277：更好的长条特效（JSE 式长按持续喷溅） =====================
	/**
	 * 起一条长按喷溅。
	 * @param strum  跟随的箭头
	 * @param lane   0-3 我方 / 4-7 对方
	 * @param endT   长按结束的绝对时间（ms）
	 */
	public function startHoldSplash(strum:StrumNote, lane:Int, endT:Float):Void
	{
		// v280 诊断
		if (!ClientPrefs.data.spBetterHoldSplash) { SustainSplash.dbg('startHoldSplash 早退：开关关着'); return; }
		// v294：没开喷溅特效就没有长条喷溅（普通模式看 splashFx，超性看 spSplashFx）
		if (!(ClientPrefs.data.superPerf ? ClientPrefs.data.spSplashFx : ClientPrefs.data.splashFx))
		{
			SustainSplash.dbg('startHoldSplash 早退：喷溅特效关着');
			return;
		}
		if (strum == null || grpHoldSplashes == null) { SustainSplash.dbg('startHoldSplash 早退：strum=' + (strum == null) + ' grp=' + (grpHoldSplashes == null)); return; }
		if (lane < 0 || lane >= MultiK.laneSlots()) { SustainSplash.dbg('startHoldSplash 早退：lane=' + lane); return; }
		SustainSplash.dbg('startHoldSplash 进入 lane=' + lane + ' endT=' + Std.int(endT) + ' now=' + Std.int(Conductor.songPosition));

		var s:SustainSplash = spHoldSplashLane[lane];
		// v315：同一条泳道上「前一条还没播完就来了下一条」时，**不要掐断前一条**。
		// 以前这里直接复用同一个实例重新 setup，前一条的收尾 end 段被当场打断，
		// 表现就是「第一个长条的喷溅还没播完就被删掉，直接跳到下一个的开始」。
		// 现在：前一条还活着就让它自己按时间轴收尾，这里另开一个实例给新长条。
		// 只要槽位上那条还活着（正在撑 / 正在播收尾 end 段）就一律不动它，新长条另开一个实例。
		if (s != null && s.alive && s.exists) s = null;

		if (s == null || !s.alive)
		{
			s = grpHoldSplashes.recycle(SustainSplash);
			if (s != null)
			{
				s.reset(0, 0);   // v279：recycle 不会自动 reset，kill 过的对象 alive 仍是 false，不 reset 就永远不画
				if (grpHoldSplashes.members.indexOf(s) < 0) grpHoldSplashes.add(s);
			}
			else
			{
				// v284：池里只有一个预热对象，被第一条长条占走后 recycle 一直返回 null，
				// 之前这里直接 return —— 于是「只有第一条长条有喷溅，其余全没有」，
				// 普通模式连续手打时表现就是「完全没有长按喷溅」。没有就新建。
				s = new SustainSplash();
				grpHoldSplashes.add(s);
			}
			// v284：新建/复用的对象都显式绑 HUD 相机，避免被主相机也画一遍导致错位
			s.cameras = [camHUD];
			spHoldSplashLane[lane] = s;
		}
		// v282：普通模式也走「按时间收尾」。
		// guitarHeroSustains 默认开启，长条按一下就整条算完，strum 会立刻回 static，
		// 靠「松手」判断会把喷溅当场收掉 —— 这就是普通模式一直看不到长按喷溅的原因。
		s.byTimeOnly = true;
		s.setupHoldSplash(strum, lane, endT);
	}

	/**
	 * 超级性能模式下每帧驱动长按喷溅。
	 * 超性没有逐颗 Note 可挂，靠时间轴上算好的 spHoldEnd（每侧每轨长按截止时间）撑住：
	 * 截止时间还在前面就保持喷溅，过了就收尾。普通模式不走这里（走真实 note 命中）。
	 */
	private function spHoldSplashTick():Void
	{
		if (grpHoldSplashes == null) return;

		if (!ClientPrefs.data.spBetterHoldSplash)
		{
			clearHoldSplashes();
			return;
		}
		// v294：超性路径同理，没开「喷溅特效（超级模式）」就不维持长条喷溅
		if (!ClientPrefs.data.spSplashFx)
		{
			clearHoldSplashes();
			return;
		}

		// v340：多 K（>4 列）在超性下 packs 的 2bit lane 装不下，spHoldEnd 拿不到，
		// 这条路径直接扫「已经判定的长条头」把喷溅起起来，不再整天看不到长条特效。
		if (MultiK.on() && MultiK.laneCount() != 4) spHoldSplashFromNotes();

		var now:Float = Conductor.songPosition;
		// v280 诊断：每 180 帧记一次 spHoldEnd（超性路径全靠它）
		if (spHoldTickDbg++ % 180 == 0)
			SustainSplash.dbg('tick now=' + Std.int(now) + ' spHoldEnd=' + [for (e in spHoldEnd) Std.int(e)].join(','));
		var laneN:Int = MultiK.laneCount();
		for (i in 0...MultiK.laneSlots())
		{
			var s:SustainSplash = spHoldSplashLane[i];
			// v286：普通模式没有 spHoldEnd 这条扫描时间轴（它是超性专属），
			// 之前这里一律读 spHoldEnd[i]，普通模式恒为 0 → endT > now 不成立 →
			// 走 else 分支当场 s.finish()，事件刚起的喷溅活不过一帧，所以「普通模式永远看不到」。
			// 普通模式改成读对象自己的 holdEndT（setup 时按 songPosition + sustainLength 写入）。
			var endT:Float = ClientPrefs.data.superPerf ? spHoldEnd[i] : (s != null ? s.holdEndT : 0.0);

			if (endT > now && (i < laneN ? playerStrums : opponentStrums) != null)
			{
				var strum:StrumNote = (i < laneN ? playerStrums : opponentStrums).members[i < laneN ? i : i - laneN];
				if (strum == null) continue;

				// v316：上一条正在播收尾 end 段时**不要复用这个实例**（会把它掐掉、直接跳下一条），
				// 让它自己把 end 播完再回收，这里另开一个给新长条。
				if (s != null && s.alive && s.ending) s = null;

				if (s == null || !s.alive || !s.started)
				{
					s = grpHoldSplashes.recycle(SustainSplash);
					if (s != null)
					{
						s.reset(0, 0);   // v279：recycle 不会自动 reset，kill 过的对象 alive 仍是 false，不 reset 就永远不画
						if (grpHoldSplashes.members.indexOf(s) < 0) grpHoldSplashes.add(s);
					}
					else
					{
						// v284：池空就新建（同普通模式，池里只有 1 个预热对象）
						s = new SustainSplash();
						grpHoldSplashes.add(s);
					}
					s.cameras = [camHUD];
					spHoldSplashLane[i] = s;
					s.byTimeOnly = true;   // 超性没有逐颗命中，strum 不会持续 confirm，只能靠时间收尾
					s.setupHoldSplash(strum, i, endT);
				}
				else
				{
					// 长条还在走，只更新截止时间（不重置动画）
					s.holdEndT = endT;
				}
			}
			else if (s != null && s.alive && !s.ending)
			{
				// v316：已经进收尾段的别再 finish() 一次（否则会把 end 从头重播/打断）
				s.finish();
				spHoldSplashLane[i] = null;
			}
		}
	}

	/** v340：多 K 超性专用 —— 扫当前窗口里「已判定、还有余量」的长条头，按 lane 起长条喷溅。
	 *  超性走批量记账，没有逐颗 goodNoteHit，所以只能这样把喷溅补回来。 */
	private function spHoldSplashFromNotes():Void
	{
		if (notes == null || grpHoldSplashes == null) return;
		var laneN:Int = MultiK.laneCount();
		if (laneN <= 4) return;
		var now:Float = Conductor.songPosition;
		for (n in notes.members)
		{
			if (n == null || !n.exists || n.isSustainNote) continue;
			if (n.sustainLength <= 0 || !n.wasGoodHit) continue;
			var endT:Float = n.strumTime + n.sustainLength;
			if (endT <= now) continue;

			var lane:Int = Std.int(Math.abs(n.noteData)) % laneN;
			var idx:Int = (n.mustPress ? 0 : laneN) + lane;
			if (idx < 0 || idx >= MultiK.laneSlots()) continue;

			var s:SustainSplash = spHoldSplashLane[idx];
			if (s != null && s.alive && s.ending) s = null;      // 收尾中的不复用
			if (s != null && s.alive) { s.holdEndT = endT; continue; }

			if (s == null || !s.alive)
			{
				s = grpHoldSplashes.recycle(SustainSplash);
				if (s != null)
				{
					s.reset(0, 0);
					if (grpHoldSplashes.members.indexOf(s) < 0) grpHoldSplashes.add(s);
				}
				else
				{
					s = new SustainSplash();
					grpHoldSplashes.add(s);
				}
			}

			var strum:StrumNote = (n.mustPress ? playerStrums : opponentStrums).members[lane];
			if (strum == null) continue;

			s.cameras = [camHUD];
			spHoldSplashLane[idx] = s;
			s.byTimeOnly = true;
			s.setupHoldSplash(strum, idx, endT);
		}
	}

	private function clearHoldSplashes():Void
	{
		// v315：同一条泳道现在可以同时存在多条喷溅（前一条在收尾、后一条在起手），
		// 所以不能只清 8 个槽位，整组里还活着的都要清，否则重开/关开关会留残影。
		if (grpHoldSplashes != null)
		{
			for (m in grpHoldSplashes.members)
			{
				if (m != null && m.alive) m.disposeNow();
			}
		}
		for (i in 0...MultiK.laneSlots()) spHoldSplashLane[i] = null;
	}

	override function destroy() {
		MemoryUtil.enable();
		oppLaneNotes.clear();   // v192：静态标记表不能跨谱面留着（否则一直持有已销毁的 Note）
		selfLaneNotes.clear();
		ChartCache.clear();
		#if LUA_ALLOWED
		for (lua in luaArray)
		{
			lua.call('onDestroy', []);
			lua.stop();
		}
		luaArray = [];
		FunkinLua.customFunctions.clear();
		#end

		#if HSCRIPT_ALLOWED
		for (script in hscriptArray)
			if(script != null)
			{
				script.call('onDestroy');
				script.destroy();
			}

		while (hscriptArray.length > 0)
			hscriptArray.pop();
		#end

		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyRelease);
		FlxG.animationTimeScale = 1;
		#if FLX_PITCH FlxG.sound.music.pitch = 1; #end
		Note.globalRgbShaders = [];
		backend.NoteTypesConfig.clearNoteTypesData();
		instance = null;
		super.destroy();
	}

	var lastStepHit:Int = -1;
	override function stepHit()
	{
		if (SONG.needsVoices && FlxG.sound.music.time >= -ClientPrefs.data.noteOffset)
		{
			var timeSub:Float = Conductor.songPosition - Conductor.offset;
			var syncTime:Float = 20 * playbackRate;
			if (Math.abs(FlxG.sound.music.time - timeSub) > syncTime ||
			(vocals.length > 0 && Math.abs(vocals.time - timeSub) > syncTime) ||
			(opponentVocals.length > 0 && Math.abs(opponentVocals.time - timeSub) > syncTime))
			{
				resyncVocals();
			}
		}

		super.stepHit();

		if(curStep == lastStepHit) {
			return;
		}

		lastStepHit = curStep;
		setOnScripts('curStep', curStep);
		callOnScripts('onStepHit');
	}

	var lastBeatHit:Int = -1;

	override function beatHit()
	{
		if(lastBeatHit >= curBeat) {
			//trace('BEAT HIT: ' + curBeat + ', LAST HIT: ' + lastBeatHit);
			return;
		}

		if (generatedMusic)
			notes.sort(FlxSort.byY, ClientPrefs.data.downScroll ? FlxSort.ASCENDING : FlxSort.DESCENDING);

		iconP1.scale.set(1.2, 1.2);
		iconP2.scale.set(1.2, 1.2);

		iconP1.updateHitbox();
		iconP2.updateHitbox();

		characterBopper(curBeat);

		super.beatHit();
		lastBeatHit = curBeat;

		setOnScripts('curBeat', curBeat);
		callOnScripts('onBeatHit');
	}

	public function characterBopper(beat:Int):Void
	{
		if (gf != null && beat % Math.round(gfSpeed * gf.danceEveryNumBeats) == 0 && !gf.getAnimationName().startsWith('sing') && !gf.stunned)
			gf.dance();
		if (boyfriend != null && beat % boyfriend.danceEveryNumBeats == 0 && !boyfriend.getAnimationName().startsWith('sing') && !boyfriend.stunned)
			boyfriend.dance();
		if (dad != null && beat % dad.danceEveryNumBeats == 0 && !dad.getAnimationName().startsWith('sing') && !dad.stunned)
			dad.dance();
	}

	public function playerDance():Void
	{
		var anim:String = boyfriend.getAnimationName();
		if(boyfriend.holdTimer > Conductor.stepCrochet * (0.0011 #if FLX_PITCH / FlxG.sound.music.pitch #end) * boyfriend.singDuration && anim.startsWith('sing') && !anim.endsWith('miss'))
			boyfriend.dance();
	}

	override function sectionHit()
	{
		if (SONG.notes[curSection] != null)
		{
			if (generatedMusic && !endingSong && !isCameraOnForcedPos)
				moveCameraSection();

			if (camZooming && FlxG.camera.zoom < 1.35 && ClientPrefs.data.camZooms)
			{
				FlxG.camera.zoom += 0.015 * camZoomingMult;
				camHUD.zoom += 0.03 * camZoomingMult;
			}

			if (SONG.notes[curSection].changeBPM)
			{
				Conductor.bpm = SONG.notes[curSection].bpm;
				setOnScripts('curBpm', Conductor.bpm);
				setOnScripts('crochet', Conductor.crochet);
				setOnScripts('stepCrochet', Conductor.stepCrochet);
			}
			setOnScripts('mustHitSection', SONG.notes[curSection].mustHitSection);
			setOnScripts('altAnim', SONG.notes[curSection].altAnim);
			setOnScripts('gfSection', SONG.notes[curSection].gfSection);
		}
		super.sectionHit();

		setOnScripts('curSection', curSection);
		callOnScripts('onSectionHit');
	}

	#if LUA_ALLOWED
	/** v195：判断自定义舞台是否有对应的脚本（lua 或 hx）。 */
	function stageScriptExists(stage:String):Bool
	{
		if (stage == null || stage.length < 1) return false;
		var lua:String = 'stages/' + stage + '.lua';
		var hx:String = 'stages/' + stage + '.hx';
		#if MODS_ALLOWED
		if (FileSystem.exists(Paths.modFolders(lua)) || FileSystem.exists(Paths.modFolders(hx))) return true;
		if (FileSystem.exists(Paths.getSharedPath(lua)) || FileSystem.exists(Paths.getSharedPath(hx))) return true;
		#end
		return false;
	}

	/** 缓存占位谱：section 都在，但 sectionNotes 全空（真正的音符在 ChartCache 的表里）。 */
	public static function isStubSong(s:SwagSong):Bool
	{
		if (s == null || s.notes == null || s.notes.length < 1) return true;
		for (i in 0...s.notes.length)
		{
			var sec:SwagSection = s.notes[i];
			if (sec != null && sec.sectionNotes != null && sec.sectionNotes.length > 0) return false;
		}
		return true;
	}

	public function startLuasNamed(luaFile:String)
	{
		#if MODS_ALLOWED
		var luaToLoad:String = Paths.modFolders(luaFile);
		if(!FileSystem.exists(luaToLoad))
			luaToLoad = Paths.getSharedPath(luaFile);

		if(FileSystem.exists(luaToLoad))
		#elseif sys
		var luaToLoad:String = Paths.getSharedPath(luaFile);
		if(OpenFlAssets.exists(luaToLoad))
		#end
		{
			for (script in luaArray)
				if(script.scriptName == luaToLoad) return false;

			new FunkinLua(luaToLoad);
			return true;
		}
		return false;
	}
	#end

	#if HSCRIPT_ALLOWED
	public function startHScriptsNamed(scriptFile:String)
	{
		#if MODS_ALLOWED
		var scriptToLoad:String = Paths.modFolders(scriptFile);
		if(!FileSystem.exists(scriptToLoad))
			scriptToLoad = Paths.getSharedPath(scriptFile);
		#else
		var scriptToLoad:String = Paths.getSharedPath(scriptFile);
		#end

		if(FileSystem.exists(scriptToLoad))
		{
			if (SScript.global.exists(scriptToLoad)) return false;

			initHScript(scriptToLoad);
			return true;
		}
		return false;
	}

	public function initHScript(file:String)
	{
		try
		{
			var newScript:HScript = new HScript(null, file);
			if(newScript.parsingException != null)
			{
				addTextToDebug('ERROR ON LOADING: ${newScript.parsingException.message}', FlxColor.RED);
				newScript.destroy();
				return;
			}

			hscriptArray.push(newScript);
			if(newScript.exists('onCreate'))
			{
				var callValue = newScript.call('onCreate');
				if(!callValue.succeeded)
				{
					for (e in callValue.exceptions)
					{
						if (e != null)
						{
							var len:Int = e.message.indexOf('\n') + 1;
							if(len <= 0) len = e.message.length;
								addTextToDebug('ERROR ($file: onCreate) - ${e.message.substr(0, len)}', FlxColor.RED);
						}
					}

					newScript.destroy();
					hscriptArray.remove(newScript);
					trace('failed to initialize tea interp!!! ($file)');
				}
				else trace('initialized tea interp successfully: $file');
			}

		}
		catch(e)
		{
			var len:Int = e.message.indexOf('\n') + 1;
			if(len <= 0) len = e.message.length;
			addTextToDebug('ERROR - ' + e.message.substr(0, len), FlxColor.RED);
			var newScript:HScript = cast (SScript.global.get(file), HScript);
			if(newScript != null)
			{
				newScript.destroy();
				hscriptArray.remove(newScript);
			}
		}
	}
	#end

	public function callOnScripts(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;
		if(args == null) args = [];
		if(exclusions == null) exclusions = [];
		if(excludeValues == null) excludeValues = [LuaUtils.Function_Continue];

		var result:Dynamic = callOnLuas(funcToCall, args, ignoreStops, exclusions, excludeValues);
		if(result == null || excludeValues.contains(result)) result = callOnHScript(funcToCall, args, ignoreStops, exclusions, excludeValues);
		return result;
	}

	public function callOnLuas(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;
		#if LUA_ALLOWED
		if(args == null) args = [];
		if(exclusions == null) exclusions = [];
		if(excludeValues == null) excludeValues = [LuaUtils.Function_Continue];

		var arr:Array<FunkinLua> = [];
		for (script in luaArray)
		{
			if(script.closed)
			{
				arr.push(script);
				continue;
			}

			if(exclusions.contains(script.scriptName))
				continue;

			var myValue:Dynamic = script.call(funcToCall, args);
			if((myValue == LuaUtils.Function_StopLua || myValue == LuaUtils.Function_StopAll) && !excludeValues.contains(myValue) && !ignoreStops)
			{
				returnVal = myValue;
				break;
			}

			if(myValue != null && !excludeValues.contains(myValue))
				returnVal = myValue;

			if(script.closed) arr.push(script);
		}

		if(arr.length > 0)
			for (script in arr)
				luaArray.remove(script);
		#end
		return returnVal;
	}

	public function callOnHScript(funcToCall:String, args:Array<Dynamic> = null, ?ignoreStops:Bool = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;

		#if HSCRIPT_ALLOWED
		if(exclusions == null) exclusions = new Array();
		if(excludeValues == null) excludeValues = new Array();
		excludeValues.push(LuaUtils.Function_Continue);

		var len:Int = hscriptArray.length;
		if (len < 1)
			return returnVal;
		for(i in 0...len) {
			var script:HScript = hscriptArray[i];
			if(script == null || !script.exists(funcToCall) || exclusions.contains(script.origin))
				continue;

			var myValue:Dynamic = null;
			try {
				var callValue = script.call(funcToCall, args);
				if(!callValue.succeeded)
				{
					var e = callValue.exceptions[0];
					if(e != null)
					{
						var len:Int = e.message.indexOf('\n') + 1;
						if(len <= 0) len = e.message.length;
						addTextToDebug('ERROR (${callValue.calledFunction}) - ' + e.message.substr(0, len), FlxColor.RED);
					}
				}
				else
				{
					myValue = callValue.returnValue;
					if((myValue == LuaUtils.Function_StopHScript || myValue == LuaUtils.Function_StopAll) && !excludeValues.contains(myValue) && !ignoreStops)
					{
						returnVal = myValue;
						break;
					}

					if(myValue != null && !excludeValues.contains(myValue))
						returnVal = myValue;
				}
			}
		}
		#end

		return returnVal;
	}

	public function setOnScripts(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		if(exclusions == null) exclusions = [];
		setOnLuas(variable, arg, exclusions);
		setOnHScript(variable, arg, exclusions);
	}

	public function setOnLuas(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		#if LUA_ALLOWED
		if(exclusions == null) exclusions = [];
		for (script in luaArray) {
			if(exclusions.contains(script.scriptName))
				continue;

			script.set(variable, arg);
		}
		#end
	}

	public function setOnHScript(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		#if HSCRIPT_ALLOWED
		if(exclusions == null) exclusions = [];
		for (script in hscriptArray) {
			if(exclusions.contains(script.origin))
				continue;

			if(!instancesExclude.contains(variable))
				instancesExclude.push(variable);
			script.set(variable, arg);
		}
		#end
	}

	function strumPlayAnim(isDad:Bool, id:Int, time:Float) {
		var spr:StrumNote = null;
		if(isDad) {
			spr = opponentStrums.members[id];
		} else {
			spr = playerStrums.members[id];
		}

		if(spr != null) {
			spr.playAnim('confirm', true);
			spr.resetAnim = time;
		}
	}

	public var ratingName:String = '?';
	public var ratingPercent:Float;
	public var ratingFC:String;
	public function RecalculateRating(badHit:Bool = false) {
		setOnScripts('score', songScore);
		setOnScripts('misses', songMisses);
		setOnScripts('hits', songHits);
		setOnScripts('combo', combo);

		var ret:Dynamic = callOnScripts('onRecalculateRating', null, true);
		if(ret != LuaUtils.Function_Stop)
		{
			ratingName = '?';
			if(totalPlayed != 0) //Prevent divide by 0
			{
				// Rating Percent
				ratingPercent = Math.min(1, Math.max(0, totalNotesHit / totalPlayed));
				//trace((totalNotesHit / totalPlayed) + ', Total: ' + totalPlayed + ', notes hit: ' + totalNotesHit);

				// Rating Name
				ratingName = ratingStuff[ratingStuff.length-1][0]; //Uses last string
				if(ratingPercent < 1)
					for (i in 0...ratingStuff.length-1)
						if(ratingPercent < ratingStuff[i][1])
						{
							ratingName = ratingStuff[i][0];
							break;
						}
			}
			fullComboFunction();
		}
		updateScore(badHit); // score will only update after rating is calculated, if it's a badHit, it shouldn't bounce
		setOnScripts('rating', ratingPercent);
		setOnScripts('ratingName', ratingName);
		setOnScripts('ratingFC', ratingFC);
	}

	#if ACHIEVEMENTS_ALLOWED
	private function checkForAchievement(achievesToCheck:Array<String> = null)
	{
		if(chartingMode) return;

		var usedPractice:Bool = (ClientPrefs.getGameplaySetting('practice') || ClientPrefs.getGameplaySetting('botplay'));
		if(cpuControlled) return;

		for (name in achievesToCheck) {
			if(!Achievements.exists(name)) continue;

			var unlock:Bool = false;
			if (name != WeekData.getWeekFileName() + '_nomiss') // common achievements
			{
				switch(name)
				{
					case 'ur_bad':
						unlock = (ratingPercent < 0.2 && !practiceMode);

					case 'ur_good':
						unlock = (ratingPercent >= 1 && !usedPractice);

					case 'oversinging':
						unlock = (boyfriend.holdTimer >= 10 && !usedPractice);

					case 'hype':
						unlock = (!boyfriendIdled && !usedPractice);

					case 'two_keys':
						unlock = (!usedPractice && keysPressed.length <= 2);

					case 'toastie':
						unlock = (!ClientPrefs.data.cacheOnGPU && !ClientPrefs.data.shaders && ClientPrefs.data.lowQuality && !ClientPrefs.data.antialiasing);

					case 'debugger':
						unlock = (songName == 'test' && !usedPractice);
				}
			}
			else // any FC achievements, name should be "weekFileName_nomiss", e.g: "week3_nomiss";
			{
				if(isStoryMode && campaignMisses + songMisses < 1 && Difficulty.getString().toUpperCase() == 'HARD'
					&& storyPlaylist.length <= 1 && !changedDifficulty && !usedPractice)
					unlock = true;
			}

			if(unlock) Achievements.unlock(name);
		}
	}
	#end

	#if (!flash && sys)
	public var runtimeShaders:Map<String, Array<String>> = new Map<String, Array<String>>();
	public function createRuntimeShader(name:String):FlxRuntimeShader
	{
		if(!ClientPrefs.data.shaders) return new FlxRuntimeShader();

		#if (!flash && MODS_ALLOWED && sys)
		if(!runtimeShaders.exists(name) && !initLuaShader(name))
		{
			FlxG.log.warn('Shader $name is missing!');
			return new FlxRuntimeShader();
		}

		var arr:Array<String> = runtimeShaders.get(name);
		return new FlxRuntimeShader(arr[0], arr[1]);
		#else
		FlxG.log.warn("Platform unsupported for Runtime Shaders!");
		return null;
		#end
	}

	public function initLuaShader(name:String, ?glslVersion:Int = 120)
	{
		if(!ClientPrefs.data.shaders) return false;

		#if (MODS_ALLOWED && !flash && sys)
		if(runtimeShaders.exists(name))
		{
			FlxG.log.warn('Shader $name was already initialized!');
			return true;
		}

		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'shaders/'))
		{
			var frag:String = folder + name + '.frag';
			var vert:String = folder + name + '.vert';
			var found:Bool = false;
			if(FileSystem.exists(frag))
			{
				frag = File.getContent(frag);
				found = true;
			}
			else frag = null;

			if(FileSystem.exists(vert))
			{
				vert = File.getContent(vert);
				found = true;
			}
			else vert = null;

			if(found)
			{
				runtimeShaders.set(name, [frag, vert]);
				//trace('Found shader $name!');
				return true;
			}
		}
			#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
			addTextToDebug('Missing shader $name .frag AND .vert files!', FlxColor.RED);
			#else
			FlxG.log.warn('Missing shader $name .frag AND .vert files!');
			#end
		#else
		FlxG.log.warn('This platform doesn\'t support Runtime Shaders!');
		#end
		return false;
	}
	#end
}
