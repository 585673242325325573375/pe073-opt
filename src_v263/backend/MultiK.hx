package backend;

import backend.ClientPrefs;
import openfl.utils.AssetType;
import flixel.input.keyboard.FlxKey;

/**
 * v319：多 K 模式（第一阶段：开关 / 列数 / 尺寸 / 材质管线）
 *
 * 这一版只做「显示层 + 读取管线」，判定、输入、统计、超级性能仍然是 4 键骨架，
 * 所以开启多 K 时会一并把 HCC 缓存与超级性能模式挡掉（它们的 pack 只压了 2 bit lane）。
 *
 * 规则（用户口径）：
 *  - 键数 n = 谱面 keyCount（缺失时按 mania + 1 兜底），任意 n 都支持；
 *  - 单键尺寸 = 4 / n（n < 4 保持正常大小，不放大）；
 *  - n 列整体仍然占原来 4 列那一段宽度，刚好塞满；
 *  - 材质强制 chip，且强制无着色器。
 */
class MultiK
{
	/** 每侧槽位上限（喷溅/长按截止时间数组按这个开） */
	public static inline var MAX_LANES:Int = 32;
	/** 强制材质包名（对应 images/noteSkins/NOTE_assets-chip.png） */
	public static inline var FORCE_SKIN:String = 'chip';

	/** 本谱面每侧列数（由谱面 keyCount 决定） */
	public static var lanes:Int = 4;
	/** 最近一次检测信息，方便 trace 排查 */
	public static var lastInfo:String = '';
	/** chip 材质是否真的存在（不存在时退回原皮肤） */
	public static var skinFound:Bool = false;

	public static inline function on():Bool
		return ClientPrefs.data != null && ClientPrefs.data.multiK;

	/** 每侧列数：没开多 K 恒为 4 */
	public static inline function laneCount():Int
		return on() ? lanes : 4;

	/** 每侧+对手侧的总槽位数（4K 时是 8，保持原行为） */
	public static inline function laneSlots():Int
	{
		var s:Int = laneCount() * 2;
		if (s < 8) s = 8;
		if (s > MAX_LANES * 2) s = MAX_LANES * 2;
		return s;
	}

	/** 箭头缩放：n < 4 保持 1.0，n >= 4 用 4/n */
	public static inline function arrowScale(n:Int = -1):Float
	{
		var c:Int = n < 0 ? laneCount() : n;
		return c < 4 ? 1.0 : 4.0 / c;
	}

	/** 喷溅缩放：与箭头同一档（4/n），n < 4 保持 1.0。
	 *  v320：喷溅的图集帧本身很大，不跟着缩的话 9K 下会把邻列整个糊住。 */
	public static inline function splashScale():Float
		return arrowScale();

	// ===== v321：多 K 输入（第一档 #2）=====

	/** 三套键位方案。刻意用与语言无关的 ASCII 名：直接当 string 选项的值存进存档 */
	public static inline var SCHEME_DEFAULT:String = 'Default (A S D F SPACE J K L ;)';
	public static inline var SCHEME_HOME:String = 'Home Row (Q W E R SPACE U I O P)';
	public static inline var SCHEME_NUM:String = 'Number Row (1 2 3 4 5 7 8 9 0)';

	public static function schemeNames():Array<String>
		return [SCHEME_DEFAULT, SCHEME_HOME, SCHEME_NUM];

	public static function schemeIndex():Int
	{
		var nm:String = (ClientPrefs.data == null) ? null : ClientPrefs.data.multiKScheme;
		if (nm == null) return 0;
		var idx:Int = schemeNames().indexOf(nm);
		return idx < 0 ? 0 : idx;
	}

	/** 角色演唱方向（0 左 / 1 下 / 2 上 / 3 右）：高列按 4 循环，
	 *  否则 9K 下第 4 列之后全部唱 singRIGHT。 */
	public static function singDir(lane:Int):Int
		return dirOf(lane);

	/**
	 * n 列的键位表；n <= 4 返回 null —— 4 键（以及更少）一律沿用原版
	 * note_left/down/up/right，不接管，保证「关掉多 K 完全一样」。
	 */
	public static function laneKeyTable(n:Int):Array<FlxKey>
	{
		if (n <= 4) return null;

		switch (schemeIndex())
		{
			case 1:   // 家用排（右手那半在 U I O P）
				switch (n)
				{
					case 5:  return [E, R, SPACE, U, I];
					case 6:  return [W, E, R, U, I, O];
					case 7:  return [W, E, R, SPACE, U, I, O];
					case 8:  return [Q, W, E, R, U, I, O, P];
					case 9:  return [Q, W, E, R, SPACE, U, I, O, P];
					case 10: return [Q, W, E, R, T, Y, U, I, O, P];
				}
			case 2:   // 数字排
				switch (n)
				{
					case 5:  return [ONE, TWO, THREE, FOUR, FIVE];
					case 6:  return [ONE, TWO, THREE, FOUR, FIVE, SIX];
					case 7:  return [ONE, TWO, THREE, FOUR, FIVE, SIX, SEVEN];
					case 8:  return [ONE, TWO, THREE, FOUR, FIVE, SIX, SEVEN, EIGHT];
					case 9:  return [ONE, TWO, THREE, FOUR, FIVE, SIX, SEVEN, EIGHT, NINE];
					case 10: return [ONE, TWO, THREE, FOUR, FIVE, SIX, SEVEN, EIGHT, NINE, ZERO];
				}
			default:  // 直线方案：9K = A S D F [空格] J K L ;
				switch (n)
				{
					case 5:  return [D, F, SPACE, J, K];
					case 6:  return [S, D, F, J, K, L];
					case 7:  return [S, D, F, SPACE, J, K, L];
					case 8:  return [A, S, D, F, J, K, L, SEMICOLON];
					case 9:  return [A, S, D, F, SPACE, J, K, L, SEMICOLON];
					case 10: return [A, S, D, F, G, H, J, K, L, SEMICOLON];
				}
		}

		// n > 10：三排键位拼起来铺满（最多 30 列）；超过 30 列的部分没有键，只能 botplay / 看
		var pool:Array<FlxKey> = laneKeyPool();
		if (pool == null || n > pool.length) return null;
		return pool.slice(0, n);
	}

	static function laneKeyPool():Array<FlxKey>
	{
		var home:Array<FlxKey> = [A, S, D, F, G, H, J, K, L, SEMICOLON];
		var top:Array<FlxKey>  = [Q, W, E, R, T, Y, U, I, O, P];
		var low:Array<FlxKey>  = [Z, X, C, V, B, N, M, COMMA, PERIOD, SLASH];
		var out:Array<FlxKey> = [];
		if (schemeIndex() == 2)
		{
			var num:Array<FlxKey> = [ONE, TWO, THREE, FOUR, FIVE, SIX, SEVEN, EIGHT, NINE, ZERO];
			for (k in num) out.push(k);
			for (k in home) out.push(k);
			for (k in top) out.push(k);
		}
		else if (schemeIndex() == 1)
		{
			for (k in top) out.push(k);
			for (k in home) out.push(k);
			for (k in low) out.push(k);
		}
		else
		{
			for (k in home) out.push(k);
			for (k in top) out.push(k);
			for (k in low) out.push(k);
		}
		return out;
	}

	/**
	 * 这一版要用的键位名列表（PlayState.keysArray 直接吃这个）。
	 * 多 K 关 / n < 4 / n == 4 时返回原版四项，保证零差别。
	 */
	public static function laneBinds():Array<String>
	{
		if (!on()) return ['note_left', 'note_down', 'note_up', 'note_right'];

		var n:Int = laneCount();
		if (n < 4)
		{
			var def:Array<String> = ['note_left', 'note_down', 'note_up', 'note_right'];
			var few:Array<String> = [];
			for (i in 0...n) few.push(def[i]);
			return few;
		}
		if (n == 4) return ['note_left', 'note_down', 'note_up', 'note_right'];

		var out:Array<String> = [];
		for (i in 0...n) out.push('mk_' + i);
		return out;
	}

	/** 上一次真正注册过的（列数 / 方案），refreshBinds 用它做零成本比对 */
	static var boundN:Int = -1;
	static var boundScheme:Int = -1;

	/** 绑定过期（列数或方案变了）就重新注册一遍；每帧调用只做两次 int 比较。
	 *  专门为了「暂停菜单里改键位方案能立刻生效」而存在。 */
	public static function refreshBinds():Void
	{
		var n:Int = laneCount();
		var sch:Int = schemeIndex();
		if (n == boundN && sch == boundScheme) return;
		boundN = n;
		boundScheme = sch;
		ensureBinds();
	}

	/**
	 * 把 mk_0..mk_(n-1) 注册进 ClientPrefs.keyBinds（Controls 直接引用同一个 Map，所以立刻生效）。
	 * 4 列 / 关掉多 K 时什么都不做。
	 * 手柄侧塞空数组 —— 多 K 暂时只认键盘，空数组走的是「没有绑定」分支。
	 */
	public static function ensureBinds():Void
	{
		var n:Int = laneCount();
		if (!on() || n < 5) return;

		var tab:Array<FlxKey> = laneKeyTable(n);
		for (i in 0...n)
		{
			var nm:String = 'mk_' + i;
			if (tab != null && i < tab.length) ClientPrefs.keyBinds.set(nm, [tab[i]]);
			else ClientPrefs.keyBinds.set(nm, [NONE]);
			if (!ClientPrefs.gamepadBinds.exists(nm)) ClientPrefs.gamepadBinds.set(nm, []);
		}
	}

	/** n < 4 时把整组往右推，让它在原 4 列宽度里居中（n >= 4 恰好铺满，不需要推） */
	public static inline function centerShift():Float
	{
		var c:Int = laneCount();
		if (c >= 4) return 0.0;
		return (4 - c) * 0.5;
	}

	public static inline function forceSkin():Bool return on();
	public static inline function forceNoShader():Bool return on();

	/** 从谱面读键数：keyCount 优先，其次 mania + 1（EK NF 那版只写 mania: 8） */
	public static function syncFromSong(song:Dynamic):Int
	{
		var n:Int = 4;
		if (on() && song != null)
		{
			var kc:Dynamic = null;
			var mn:Dynamic = null;
			try kc = Reflect.field(song, 'keyCount') catch (e:Dynamic) {}
			try mn = Reflect.field(song, 'mania') catch (e:Dynamic) {}

			var kcI:Int = (kc == null) ? 0 : Std.int(kc);
			var mnI:Int = (mn == null) ? 0 : Std.int(mn);
			if (kcI > 0) n = kcI;
			else if (mnI > 0) n = mnI + 1;

			lastInfo = 'lanes=' + n + ' keyCount=' + kcI + ' mania=' + mnI;
			trace('[MultiK] ' + lastInfo);
		}
		if (n < 1) n = 4;
		if (n > MAX_LANES) n = MAX_LANES;
		lanes = n;
		refreshBinds();   // v321：按 n 注册 mk_* 键位
		return laneCount();
	}

	/** chip 皮肤是否存在（不存在就退回原皮肤，避免整屏箭头空图） */
	public static function checkSkin():Bool
	{
		if (!on()) { skinFound = false; return false; }
		var postfix:String = '-' + FORCE_SKIN;
		skinFound = Paths.fileExists('images/' + objects.Note.defaultNoteSkin + postfix + '.png', AssetType.IMAGE);
		if (!skinFound) trace('[MultiK] 找不到 images/' + objects.Note.defaultNoteSkin + postfix + '.png，材质退回原皮肤');
		return skinFound;
	}

	// ===== v339：列编号表（菱形中缝 / chip / EK 额外四色）=====

	/** 每列的图形·颜色编号，索引 = 键数。
	 *  0 紫左 / 1 青下 / 2 绿上 / 3 红右（原版四色，走 arrowRGB）
	 *  4 菱形（EK 的 rombus 帧 + EK 灰）  5 黄 / 6 紫 / 7 红 / 8 蓝（EK 额外四色）  9 chip */
	static var LANE_CODE:Array<Array<Int>> = [
		[],
		[4],                          // 1K
		[0, 3],                       // 2K
		[0, 4, 3],                    // 3K
		[0, 1, 2, 3],                 // 4K（原版，不接管）
		[0, 1, 4, 2, 3],              // 5K
		[0, 2, 3, 5, 1, 8],           // 6K
		[0, 2, 3, 4, 5, 1, 8],        // 7K
		[0, 1, 2, 3, 5, 6, 7, 8],     // 8K
		[0, 1, 2, 3, 4, 5, 6, 7, 8]   // 9K
	];

	public static inline var CODE_DIAMOND:Int = 4;
	public static inline var CODE_CHIP:Int = 9;
	public static inline var GRAY_BODY:Int = 0xFF999999;
	public static inline var GRAY_HILITE:Int = 0xFFFFFFFF;
	public static inline var GRAY_OUTLINE:Int = 0xFF201E31;

	static var EXTRA_RGB:Array<Array<Int>> = [
		[0xFF22FFFF, 0xFFFFFFFF, 0xFF993300],   // 5 黄
		[0xFF8B4AFF, 0xFFFFFFFF, 0xFF3B177D],   // 6 紫
		[0xFFFF0000, 0xFFFFFFFF, 0xFF660000],   // 7 红
		[0xFF0033FF, 0xFFFFFFFF, 0xFF000066]    // 8 蓝
	];

	/** 当前选中的材质包名（小写、空格转下划线）；默认包返回空串 */
	public static function packName():String
	{
		var cp = ClientPrefs.data;
		if (cp == null) return '';
		var nm:String = cp.noteSkin;
		if (nm == null) return '';
		if (ClientPrefs.defaultData != null && nm == ClientPrefs.defaultData.noteSkin) return '';
		return nm.trim().toLowerCase().replace(' ', '_');
	}

	/** 选中的材质包本身就是 chip 包 → 多 K 一律全 chip（菱形也让位） */
	public static function chipPackSelected():Bool
		return on() && (packName() == 'chip' || packName() == 'chip_gray' || packName() == 'chip-gray');

	/** 当前材质包对应的 chip 图集（优先「包名-chip」，没有再退默认 NOTE_assets-chip） */
	public static function chipSkinForPack():String
	{
		var base:String = 'noteSkins/NOTE_assets';
		var pk:String = packName();
		if (pk.length > 0)
		{
			var withPack:String = base + '-' + pk + '-' + FORCE_SKIN;
			if (Paths.fileExists('images/' + withPack + '.png', AssetType.IMAGE)) return withPack;
		}
		var plain:String = base + '-' + FORCE_SKIN;
		if (Paths.fileExists('images/' + plain + '.png', AssetType.IMAGE)) return plain;
		return pk.length > 0 ? (base + '-' + pk + '-' + FORCE_SKIN) : plain;
	}

	/** 原始列编号（不受「chip 材质包」影响），索引语义见 LANE_CODE */
	public static function laneCodeRaw(lane:Int):Int
	{
		var d:Int = lane % 4;
		if (d < 0) d += 4;
		if (!on()) return d;
		if (laneCount() == 4) return d;              // 4K 原版不接管
		var n:Int = lanes;
		if (n > 9) return CODE_CHIP;                 // 10K 及以上：全 chip
		if (n < 1 || n >= LANE_CODE.length) return d;
		var tab:Array<Int> = LANE_CODE[n];
		if (tab == null || tab.length < 1) return d;
		var i:Int = lane % tab.length;
		if (i < 0) i += tab.length;
		return tab[i];
	}

	/** 实际图形编号：选了 chip 材质包就一律 CODE_CHIP（菱形也让位），否则同原始表 */
	public static function laneCode(lane:Int):Int
	{
		if (!on() || laneCount() == 4) return laneCodeRaw(lane);
		if (chipPackSelected()) return CODE_CHIP;
		return laneCodeRaw(lane);
	}

	public static function isChipLane(lane:Int):Bool
	{
		if (!on() || laneCount() == 4) return false;
		if (chipPackSelected()) return true;          // chip 材质包：全列 chip
		return laneCodeRaw(lane) == CODE_CHIP;
	}

	public static function isDiamondLane(lane:Int):Bool
	{
		if (!on() || laneCount() == 4) return false;
		if (chipPackSelected()) return false;         // chip 材质包：菱形让位，全 chip
		return laneCodeRaw(lane) == CODE_DIAMOND;
	}

	/** 0 左 / 1 下 / 2 上 / 3 右；菱形按 EK 算「上」，chip 按列号 %4 */
	public static function dirOf(lane:Int):Int
	{
		var c:Int = laneCodeRaw(lane);   // v341：图形可变、方向不变（chip 包里中缝仍是「上」）
		switch (c)
		{
			case 5: return 0;
			case 6: return 1;
			case 7: return 2;
			case 8: return 3;
			case 4: return 2;
			case 9:
				var d0:Int = lane % 4;
				return d0 < 0 ? d0 + 4 : d0;
			default: return c % 4;
		}
	}

	/** 原版四色按方向取（0 紫左 / 1 青下 / 2 绿上 / 3 红右） */
	static function arrowRgbByDir(lane:Int):Array<Int>
	{
		var i:Int = dirOf(lane) % 4;
		if (i < 0) i += 4;
		var arr:Array<flixel.util.FlxColor> = null;
		if (ClientPrefs.data != null)
			arr = states.PlayState.isPixelStage ? ClientPrefs.data.arrowRGBPixel[i] : ClientPrefs.data.arrowRGB[i];
		if (arr == null || arr.length < 3) return [0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFF];
		return [arr[0], arr[1], arr[2]];
	}

	public static function lanePalette(lane:Int):Array<Int>
	{
		var c:Int = laneCodeRaw(lane);   // 颜色按原始列语义（图形可由 chip 包覆盖，颜色不变）
		// v343：不论哪个材质包，菱形位与 ≥10K 的 chip 位一律同一套灰；
		// chip 材质包只是把「图形」全换成 chip（laneCode），颜色规则与其它包完全一致。
		if (c == CODE_DIAMOND || c == CODE_CHIP) return [GRAY_BODY, GRAY_HILITE, GRAY_OUTLINE];
		if (c >= 5 && c <= 8) return EXTRA_RGB[c - 5];
		return arrowRgbByDir(lane);
	}

	public static function useLanePalette():Bool
		return on() && laneCount() != 4;

	public static function strumName(lane:Int):String
	{
		if (isDiamondLane(lane)) return 'ROMBUS';
		var d:Int = dirOf(lane) % 4;
		if (d < 0) d += 4;
		return ['LEFT', 'DOWN', 'UP', 'RIGHT'][d];
	}

	public static inline var DIAMOND_SKIN:String = 'NOTE_assets-ek';
	public static function diamondSkin():String
		return 'noteSkins/' + DIAMOND_SKIN;
	public static inline function diamondFrame():String
		return 'rombus';

}
