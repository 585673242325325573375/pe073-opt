package backend;

import ClientPrefs;

/**
 * 引擎兼容层：Psych Engine 0.7.3 语义仿真（JSE 1.51.1 底座）。
 *
 * 设计参考 SeiunEngine 的 CompatEngine：**版本差异只在这里判断，不散落各处**。
 * 玩家可在 设置 → 杂项 里打开 `compatibility_mode` 强制 0.7.3；
 * 打开 Auto 探测时由 backend.CompatDetect 按模组内容自动判定。
 *
 * 档位：
 *   - Auto     : 自动（探测不到时按 compatibility_mode 兜底：true=0.7.3，false=原生）
 *   - Native   : JSE 1.51.1 原生行为
 *   - 0.7.3    : 模拟 Psych Engine 0.7.3 行为
 *   - 1.0.4    : 模拟 Psych Engine 1.0.4 行为（原生之上补 1.0.4 专属默认值）
 *
 * 内存上下文层（永不落盘）：
 *   - CTX_MOD    模组级探测结果
 *   - CTX_SONG   歌曲级（谱面证据叠加）
 *   - CTX_REPLAY 回放录制时的版本，优先级最高
 * 再叠加 lockSongVersion()：进曲钉死版本，曲中改设置只影响下一曲。
 */
class CompatEngine
{
	public static final AUTO:String = 'Auto';
	public static final NATIVE:String = 'Native';
	public static final PE_073:String = '0.7.3';
	public static final PE_104:String = '1.0.4';

	/** 合法取值，供设置项与校验使用。 */
	public static final VALUES:Array<String> = [AUTO, NATIVE, PE_073, PE_104];

	// ── 内存上下文层 ──
	public static inline var CTX_NONE:Int = 0;
	public static inline var CTX_MOD:Int = 1;
	public static inline var CTX_SONG:Int = 2;
	public static inline var CTX_REPLAY:Int = 3;

	static var _ctxVersion:String = null;
	static var _ctxSource:String = '';
	static var _ctxPrio:Int = CTX_NONE;

	/** 进曲时钉死的版本（最高优先级，离开曲目时清掉）。 */
	static var _lockVersion:String = null;

	// 缓存上次解析的输入，避免每帧重复计算
	static var _rawSel:String = null;
	static var _rawMode:Bool = false;
	static var _rawCtxVersion:String = null;
	static var _rawCtxPrio:Int = CTX_NONE;
	static var _rawLock:String = null;
	static var _valid:Bool = false;

	static var _resolved:String = NATIVE;
	static var _cNative:Bool = true;
	static var _c073:Bool = false;
	static var _c104:Bool = false;

	/** 设置被外部改动后调用，下一次访问重算。 */
	public static function refresh():Void
	{
		_valid = false;
	}

	inline static function sync():Void
	{
		var sel:String = ClientPrefs.compatEngine;
		var mode:Bool = ClientPrefs.compatibility_mode;

		if (_valid && sel == _rawSel && mode == _rawMode
			&& _ctxVersion == _rawCtxVersion && _ctxPrio == _rawCtxPrio
			&& _lockVersion == _rawLock)
			return;

		_rawSel = sel;
		_rawMode = mode;
		_rawCtxVersion = _ctxVersion;
		_rawCtxPrio = _ctxPrio;
		_rawLock = _lockVersion;

		if (sel == null || sel.length == 0 || !VALUES.contains(sel))
			sel = AUTO;

		_resolved = computeResolved(sel, mode, false);
		_cNative = (_resolved == NATIVE);
		_c073 = (_resolved == PE_073);
		_c104 = (_resolved == PE_104);
		_valid = true;
	}

	/**
	 * 优先级：曲目锁 > 回放记录 > 手动选择 > 自动探测 > 旧 compatibility_mode 兜底。
	 * @param ignoreLock 只看设置本身会解析成什么（设置页比较状态行用）。
	 */
	static function computeResolved(sel:String, mode:Bool, ignoreLock:Bool):String
	{
		if (!ignoreLock && _lockVersion != null) return _lockVersion;
		if (_ctxVersion != null && _ctxPrio >= CTX_REPLAY) return _ctxVersion;
		if (sel != AUTO) return sel;
		if (_ctxVersion != null) return _ctxVersion;
		return mode ? PE_073 : NATIVE;
	}

	/** 只看存档里的选择会解析成什么，忽略曲目锁。 */
	public static function previewResolved():String
	{
		var sel:String = ClientPrefs.compatEngine;
		if (sel == null || sel.length == 0 || !VALUES.contains(sel))
			sel = AUTO;
		return computeResolved(sel, ClientPrefs.compatibility_mode, true);
	}

	/** 写入一层上下文（version 为 null 等价于清掉这一层）。 */
	public static function setContext(version:String, source:String, priority:Int):Void
	{
		if (version == null || priority <= CTX_NONE)
		{
			clearContext(priority);
			return;
		}
		if (priority >= _ctxPrio)
		{
			_ctxVersion = version;
			_ctxSource = source == null ? '' : source;
			_ctxPrio = priority;
			_valid = false;
		}
	}

	/** 只清掉**正好**是这一层优先级的上下文（别的层不受影响）。 */
	public static function clearContext(priority:Int):Void
	{
		if (_ctxPrio != CTX_NONE && _ctxPrio == priority)
		{
			_ctxVersion = null;
			_ctxSource = '';
			_ctxPrio = CTX_NONE;
			_valid = false;
		}
	}

	/** 当前上下文层来源: '' / 'mod' / 'song' / 'modsong' / 'replay'。 */
	public static function contextSource():String
	{
		return (_ctxVersion == null) ? '' : _ctxSource;
	}

	public static function contextVersion():String
	{
		return _ctxVersion;
	}

	/** 进曲时把本曲版本钉死，曲中改设置只影响下一曲。 */
	public static function lockSongVersion(version:String):Void
	{
		if (version == null || version.length == 0) return;
		_lockVersion = version;
		_valid = false;
	}

	public static function unlockSong():Void
	{
		if (_lockVersion == null) return;
		_lockVersion = null;
		_valid = false;
	}

	public static function songLocked():Bool
	{
		return _lockVersion != null;
	}

	/** 当前生效的引擎标识（Auto 已解析成具体版本）。 */
	public static function current():String
	{
		sync();
		return _resolved;
	}

	/** 当前是否为 JSE 原生行为。 */
	public static function isNative():Bool
	{
		sync();
		return _cNative;
	}

	/** 当前是否模拟 Psych Engine 0.7.3。 */
	public static function is073():Bool
	{
		sync();
		return _c073;
	}

	/** 当前是否模拟 Psych Engine 1.0.4。 */
	public static function is104():Bool
	{
		sync();
		return _c104;
	}

	/** 现代（0.7.3 / 1.0.4）共有行为：带 Pre 回调、onEvent 传 strumTime 等。 */
	public static function isModern():Bool
	{
		sync();
		return _c073 || _c104;
	}

	/**
	 * 旧 `compatibility_mode` 布尔语义（给 Lua / HScript 全局变量用）：
	 * 非原生即为 true。
	 */
	public static function compatMode():Bool
	{
		sync();
		return !_cNative;
	}

	// ======================================================================
	// 版本相关的可选参数默认值
	//
	// 这些函数只用于"调用方省略参数"的情形，显式传参永远优先。
	// 取值依据 Psych 0.7.3 / 1.0.4 两个版本的原生默认值。
	// ======================================================================

	/** setHealth() 省略参数时的血量默认值（0.7.3 = 0，1.0.4 = 1）。 */
	public static function defaultHealth():Float
	{
		return is104() ? 1 : 0;
	}

	/** loadFrames / makeAnimatedLuaSprite 省略 spriteType 时的默认值。 */
	public static function defaultSpriteType():String
	{
		return is104() ? 'auto' : 'sparrow';
	}

	/** setObjectCamera 省略 camera 时的默认值（0.7.3 = ''，1.0.4 = 'game'）。 */
	public static function defaultCamera():String
	{
		return is104() ? 'game' : '';
	}

	/** getMouseX/Y、getScreenPositionX/Y 省略 camera 时的默认值。 */
	public static function defaultMouseCamera():String
	{
		return is104() ? 'game' : '';
	}

	/** mouseClicked / mousePressed / mouseReleased 省略 button 时的默认值。 */
	public static function defaultMouseButton():String
	{
		return 'left';
	}

	/** setAchievementScore 省略 value 时的默认值（0.7.3 = 1，1.0.4 = 0）。 */
	public static function defaultAchievementScore():Float
	{
		return is104() ? 0 : 1;
	}

	/**
	 * startTween 的回调 tag 前缀：1.0.4 起带 'tween_' 前缀，0.7.3 没有。
	 * 模组回调里普遍用自己传进去的 tag 名匹配，所以这里必须按版本取。
	 */
	public static function tweenTag(tag:String):String
	{
		return is104() ? 'tween_' + tag : tag;
	}
}