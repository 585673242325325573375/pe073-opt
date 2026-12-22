package;

import flixel.util.FlxColor;
import flixel.util.FlxSave;

/**
 * Psych Engine 0.7.3 的 SaveVariables 兼容影子（JS Engine 1.51.1 上）
 *
 * 0.7.3 起设置变成数据对象：模组写 `ClientPrefs.data.downScroll`
 * 1.51.1 仍是静态字段：`ClientPrefs.downScroll`
 * 本类让两种写法读写同一份值，模组不用改。
 *
 * - 33 个双方同名同类型的字段：get/set 直通 ClientPrefs 静态
 * - 4 个 0.7.3 独有字段：本地兜底，不参与原引擎逻辑，读到默认值也不会崩
 */
class SaveVariables
{
	// ===== 0.7.3 有、1.51.1 无同名同义字段的 4 个：能转发的转发，转不了的本地持久化 =====

	/** 抗锯齿：JSE 侧是 ClientPrefs.globalAntialiasing，转发后设置真的生效 */
	public var antialiasing(get, set):Bool;
	inline function get_antialiasing():Bool return ClientPrefs.globalAntialiasing;
	inline function set_antialiasing(v:Bool):Bool
	{
		ClientPrefs.globalAntialiasing = v;
		return v;
	}

	/** 溅射皮肤：JSE 侧是 ClientPrefs.splashType，转发后真的会换皮肤 */
	public var splashSkin(get, set):String;
	inline function get_splashSkin():String return ClientPrefs.splashType;
	inline function set_splashSkin(v:String):String
	{
		ClientPrefs.splashType = v;
		return v;
	}

	/** 溅射透明度：JSE 无对应字段，本地保存并通过独立存档持久化 */
	public var splashAlpha:Float = 0.6;

	/** 吉他英雄长条：JSE 无对应字段，本地保存并通过独立存档持久化 */
	public var guitarHeroSustains:Bool = true;

	public function new() {}

	// ===== 以下 33 个全部直通 ClientPrefs 静态字段 =====
	public var downScroll(get, set):Bool;
	inline function get_downScroll():Bool return ClientPrefs.downScroll;
	inline function set_downScroll(v:Bool):Bool
	{
		ClientPrefs.downScroll = v;
		return v;
	}

	public var middleScroll(get, set):Bool;
	inline function get_middleScroll():Bool return ClientPrefs.middleScroll;
	inline function set_middleScroll(v:Bool):Bool
	{
		ClientPrefs.middleScroll = v;
		return v;
	}

	public var opponentStrums(get, set):Bool;
	inline function get_opponentStrums():Bool return ClientPrefs.opponentStrums;
	inline function set_opponentStrums(v:Bool):Bool
	{
		ClientPrefs.opponentStrums = v;
		return v;
	}

	public var showFPS(get, set):Bool;
	inline function get_showFPS():Bool return ClientPrefs.showFPS;
	inline function set_showFPS(v:Bool):Bool
	{
		ClientPrefs.showFPS = v;
		return v;
	}

	public var flashing(get, set):Bool;
	inline function get_flashing():Bool return ClientPrefs.flashing;
	inline function set_flashing(v:Bool):Bool
	{
		ClientPrefs.flashing = v;
		return v;
	}

	public var autoPause(get, set):Bool;
	inline function get_autoPause():Bool return ClientPrefs.autoPause;
	inline function set_autoPause(v:Bool):Bool
	{
		ClientPrefs.autoPause = v;
		return v;
	}

	public var noteSkin(get, set):String;
	inline function get_noteSkin():String return ClientPrefs.noteSkin;
	inline function set_noteSkin(v:String):String
	{
		ClientPrefs.noteSkin = v;
		return v;
	}

	public var lowQuality(get, set):Bool;
	inline function get_lowQuality():Bool return ClientPrefs.lowQuality;
	inline function set_lowQuality(v:Bool):Bool
	{
		ClientPrefs.lowQuality = v;
		return v;
	}

	public var shaders(get, set):Bool;
	inline function get_shaders():Bool return ClientPrefs.shaders;
	inline function set_shaders(v:Bool):Bool
	{
		ClientPrefs.shaders = v;
		return v;
	}

	public var cacheOnGPU(get, set):Bool;
	inline function get_cacheOnGPU():Bool return ClientPrefs.cacheOnGPU;
	inline function set_cacheOnGPU(v:Bool):Bool
	{
		ClientPrefs.cacheOnGPU = v;
		return v;
	}

	public var framerate(get, set):Int;
	inline function get_framerate():Int return ClientPrefs.framerate;
	inline function set_framerate(v:Int):Int
	{
		ClientPrefs.framerate = v;
		return v;
	}

	public var camZooms(get, set):Bool;
	inline function get_camZooms():Bool return ClientPrefs.camZooms;
	inline function set_camZooms(v:Bool):Bool
	{
		ClientPrefs.camZooms = v;
		return v;
	}

	public var hideHud(get, set):Bool;
	inline function get_hideHud():Bool return ClientPrefs.hideHud;
	inline function set_hideHud(v:Bool):Bool
	{
		ClientPrefs.hideHud = v;
		return v;
	}

	public var noteOffset(get, set):Int;
	inline function get_noteOffset():Int return ClientPrefs.noteOffset;
	inline function set_noteOffset(v:Int):Int
	{
		ClientPrefs.noteOffset = v;
		return v;
	}

	public var arrowRGB(get, set):Array<Array<FlxColor>>;
	inline function get_arrowRGB():Array<Array<FlxColor>> return ClientPrefs.arrowRGB;
	inline function set_arrowRGB(v:Array<Array<FlxColor>>):Array<Array<FlxColor>>
	{
		ClientPrefs.arrowRGB = v;
		return v;
	}

	public var arrowRGBPixel(get, set):Array<Array<FlxColor>>;
	inline function get_arrowRGBPixel():Array<Array<FlxColor>> return ClientPrefs.arrowRGBPixel;
	inline function set_arrowRGBPixel(v:Array<Array<FlxColor>>):Array<Array<FlxColor>>
	{
		ClientPrefs.arrowRGBPixel = v;
		return v;
	}

	public var ghostTapping(get, set):Bool;
	inline function get_ghostTapping():Bool return ClientPrefs.ghostTapping;
	inline function set_ghostTapping(v:Bool):Bool
	{
		ClientPrefs.ghostTapping = v;
		return v;
	}

	public var timeBarType(get, set):String;
	inline function get_timeBarType():String return ClientPrefs.timeBarType;
	inline function set_timeBarType(v:String):String
	{
		ClientPrefs.timeBarType = v;
		return v;
	}

	public var scoreZoom(get, set):Bool;
	inline function get_scoreZoom():Bool return ClientPrefs.scoreZoom;
	inline function set_scoreZoom(v:Bool):Bool
	{
		ClientPrefs.scoreZoom = v;
		return v;
	}

	public var noReset(get, set):Bool;
	inline function get_noReset():Bool return ClientPrefs.noReset;
	inline function set_noReset(v:Bool):Bool
	{
		ClientPrefs.noReset = v;
		return v;
	}

	public var healthBarAlpha(get, set):Float;
	inline function get_healthBarAlpha():Float return ClientPrefs.healthBarAlpha;
	inline function set_healthBarAlpha(v:Float):Float
	{
		ClientPrefs.healthBarAlpha = v;
		return v;
	}

	public var hitsoundVolume(get, set):Float;
	inline function get_hitsoundVolume():Float return ClientPrefs.hitsoundVolume;
	inline function set_hitsoundVolume(v:Float):Float
	{
		ClientPrefs.hitsoundVolume = v;
		return v;
	}

	public var pauseMusic(get, set):String;
	inline function get_pauseMusic():String return ClientPrefs.pauseMusic;
	inline function set_pauseMusic(v:String):String
	{
		ClientPrefs.pauseMusic = v;
		return v;
	}

	public var checkForUpdates(get, set):Bool;
	inline function get_checkForUpdates():Bool return ClientPrefs.checkForUpdates;
	inline function set_checkForUpdates(v:Bool):Bool
	{
		ClientPrefs.checkForUpdates = v;
		return v;
	}

	public var comboStacking(get, set):Bool;
	inline function get_comboStacking():Bool return ClientPrefs.comboStacking;
	inline function set_comboStacking(v:Bool):Bool
	{
		ClientPrefs.comboStacking = v;
		return v;
	}

	public var gameplaySettings(get, set):Map<String, Dynamic>;
	inline function get_gameplaySettings():Map<String, Dynamic> return ClientPrefs.gameplaySettings;
	inline function set_gameplaySettings(v:Map<String, Dynamic>):Map<String, Dynamic>
	{
		ClientPrefs.gameplaySettings = v;
		return v;
	}

	public var comboOffset(get, set):Array<Int>;
	inline function get_comboOffset():Array<Int> return ClientPrefs.comboOffset;
	inline function set_comboOffset(v:Array<Int>):Array<Int>
	{
		ClientPrefs.comboOffset = v;
		return v;
	}

	public var ratingOffset(get, set):Int;
	inline function get_ratingOffset():Int return ClientPrefs.ratingOffset;
	inline function set_ratingOffset(v:Int):Int
	{
		ClientPrefs.ratingOffset = v;
		return v;
	}

	public var sickWindow(get, set):Float;
	inline function get_sickWindow():Float return ClientPrefs.sickWindow;
	inline function set_sickWindow(v:Float):Float
	{
		ClientPrefs.sickWindow = v;
		return v;
	}

	public var goodWindow(get, set):Float;
	inline function get_goodWindow():Float return ClientPrefs.goodWindow;
	inline function set_goodWindow(v:Float):Float
	{
		ClientPrefs.goodWindow = v;
		return v;
	}

	public var badWindow(get, set):Float;
	inline function get_badWindow():Float return ClientPrefs.badWindow;
	inline function set_badWindow(v:Float):Float
	{
		ClientPrefs.badWindow = v;
		return v;
	}

	public var safeFrames(get, set):Float;
	inline function get_safeFrames():Float return ClientPrefs.safeFrames;
	inline function set_safeFrames(v:Float):Float
	{
		ClientPrefs.safeFrames = v;
		return v;
	}

	public var discordRPC(get, set):Bool;
	inline function get_discordRPC():Bool return ClientPrefs.discordRPC;
	inline function set_discordRPC(v:Bool):Bool
	{
		ClientPrefs.discordRPC = v;
		return v;
	}

	// ===== [S2] 本地字段持久化：独立存档，不动 JSE 主存档格式 =====

	/** 独立存档句柄，文件名为 jse073_extras，与 ClientPrefs 主存档互不影响 */
	public static var extrasSave:FlxSave = null;

	/**
	 * 从独立存档读回 2 个纯本地字段（splashAlpha / guitarHeroSustains）。
	 * 另外 2 个（antialiasing / splashSkin）已转发到 ClientPrefs，由主存档负责。
	 */
	public static function loadExtras():Void
	{
		if (extrasSave == null)
		{
			extrasSave = new FlxSave();
			extrasSave.bind(EXTRAS_SAVE_NAME, CoolUtil.getSavePath());
		}
		if (extrasSave.data == null) return;

		var inst:SaveVariables = ClientPrefs.data;
		if (inst == null) return;

		var alpha:Dynamic = Reflect.field(extrasSave.data, 'splashAlpha');
		if (alpha != null) inst.splashAlpha = cast alpha;

		var sustains:Dynamic = Reflect.field(extrasSave.data, 'guitarHeroSustains');
		if (sustains != null) inst.guitarHeroSustains = cast sustains;
	}

	/** 把 2 个纯本地字段写进独立存档 */
	public static function saveExtras():Void
	{
		if (extrasSave == null)
		{
			extrasSave = new FlxSave();
			extrasSave.bind(EXTRAS_SAVE_NAME, CoolUtil.getSavePath());
		}
		if (extrasSave.data == null) return;

		var inst:SaveVariables = ClientPrefs.data;
		if (inst == null) return;

		Reflect.setField(extrasSave.data, 'splashAlpha', inst.splashAlpha);
		Reflect.setField(extrasSave.data, 'guitarHeroSustains', inst.guitarHeroSustains);
		extrasSave.flush();
	}

	static inline var EXTRAS_SAVE_NAME:String = 'jse073_extras';

}