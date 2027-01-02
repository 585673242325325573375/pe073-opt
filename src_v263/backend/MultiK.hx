package backend;

import backend.ClientPrefs;
import openfl.utils.AssetType;
import flixel.input.keyboard.FlxKey;

/**
 * v326：多 K 模式（原生多 K · 原版材质包 + chip 混搭版）
 *
 * 规则（用户口径）：
 *  - 键数 n = 谱面 keyCount（缺失时按 mania + 1 兜底），任意 n 都支持；
 *  - 单键尺寸 = 4 / n（n < 4 保持正常大小，不放大），n 列仍然占原来 4 列那段宽度；
 *  - 不再用 EK+ 字母图集；方向列（L/D/U/R）用玩家当前材质包的箭头，chip 列（居中无方向列）
 *    只借 chip 的箭头头部，长条 / 尾段 / 接键永远从材质包取，chip 永不出长条、不出接键；
 *  - 1K: chip ｜ 2K: L R ｜ 3K: L chip R ｜ 4K: 原版不动 ｜ 5K: L D chip U R
 *    6K: L U R L D R ｜ 7K: L U R chip L D R ｜ 8K: L D U R L D U R
 *    9K: L D U R chip L D U R ｜ ≥10K: 全部 chip；
 *  - 色彩只有一条开关：系统「无着色器渲染」（ClientPrefs.noteNoShader）
 *      · 着色器开 → ≤9K 方向列照 4K 着色，chip 列统一灰（NOTE_assets-chip-gray）；
 *                  ≥10K 全部灰；
 *      · 无着色   → ≤9K 全部原色（材质包/chip 自带色，不灰化）；
 *                  ≥10K 用顶点色按 lane%4 循环四主色；
 *  - 材质包切成 chip 时：全部列都用 chip，但「原生就是 chip 的列」灰、其余列照箭头颜色；
 *  - 多 K 开关同时是 HCC 定长表 / 完整 JSON 的分流器（多 K 只走 JSON）。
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
	public static function arrowScale(n:Int = -1):Float
	{
		if (ekOn()) return ekScale();            // v337：EK 模式按 EK 的自适应缩放
		var c:Int = n < 0 ? laneCount() : n;
		return c < 4 ? 1.0 : 4.0 / c;
	}

	/** 喷溅缩放：与箭头同一档（4/n），n < 4 保持 1.0。
	 *  v320：喷溅的图集帧本身很大，不跟着缩的话 9K 下会把邻列整个糊住。 */
	public static inline function splashScale():Float
		return arrowScale();

	// ===== v337：PE:EK 图集 + EK 的键位表 / 摆放 =====

	/** 运行时探测：images/noteSkins/NOTE_assets-ek.png 存在就整条切 EK 方案
	 *  （图集、每列图形、配色、列距全都按 EK 的 extrakeys.json 来）。 */
	public static var ekAtlas:Bool = false;
	public static inline var EK_SKIN:String = 'NOTE_assets-ek';

	public static inline function ekOn():Bool
		return on() && ekAtlas;

	/** EK 的 keys[mania].notes（mania = 键数-1）：每列用哪个音符索引 0–17 */
	static var EK_KEYS:Array<Array<Int>> = [
		[4],                                                       // 1K
		[0, 3],                                                    // 2K
		[0, 4, 3],                                                 // 3K
		[0, 1, 2, 3],                                              // 4K
		[0, 1, 4, 2, 3],                                           // 5K
		[0, 2, 3, 5, 1, 8],                                        // 6K
		[0, 2, 3, 4, 5, 1, 8],                                     // 7K
		[0, 1, 2, 3, 5, 6, 7, 8],                                  // 8K
		[0, 1, 2, 3, 4, 5, 6, 7, 8],                               // 9K
		[0, 1, 2, 3, 4, 13, 5, 6, 7, 8],                           // 10K
		[0, 1, 2, 3, 9, 4, 12, 5, 6, 7, 8],                        // 11K
		[0, 1, 2, 3, 9, 10, 11, 12, 5, 6, 7, 8],                   // 12K
		[0, 1, 2, 3, 9, 10, 13, 11, 12, 5, 6, 7, 8],               // 13K
		[0, 1, 2, 3, 9, 10, 4, 13, 11, 12, 5, 6, 7, 8],            // 14K
		[0, 1, 2, 3, 9, 10, 4, 13, 4, 11, 12, 5, 6, 7, 8],         // 15K
		[0, 1, 2, 3, 9, 10, 11, 12, 14, 15, 16, 17, 5, 6, 7, 8],   // 16K
		[0, 1, 2, 3, 9, 10, 11, 12, 13, 14, 15, 16, 17, 5, 6, 7, 8], // 17K
		[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17] // 18K
	];

	/** 18 个索引 → 下落帧名前缀（帧名 = 名字 + '0000'） */
	static var EK_SHAPE:Array<String> = ['purple', 'blue', 'green', 'red', 'rombus',
		'purple', 'blue', 'green', 'red',
		'circle', 'circle', 'circle', 'circle', 'circle', 'circle', 'circle', 'circle', 'circle'];

	/** 18 个索引 → 接键静态帧（arrow + 这个） */
	static var EK_STRUM:Array<String> = ['LEFT', 'DOWN', 'UP', 'RIGHT', 'ROMBUS',
		'LEFT', 'DOWN', 'UP', 'RIGHT',
		'CIRCLE', 'CIRCLE', 'CIRCLE', 'CIRCLE', 'CIRCLE', 'CIRCLE', 'CIRCLE', 'CIRCLE', 'CIRCLE'];

	/** 18 个索引 → 接键动画名（动画帧 = 名字 + ' press' / ' confirm'） */
	static var EK_ANIM:Array<String> = ['left', 'down', 'up', 'right', 'rombus',
		'left', 'down', 'up', 'right',
		'circle', 'circle', 'circle', 'circle', 'circle', 'circle', 'circle', 'circle', 'circle'];

	/** 18 个索引 → 角色演唱方向（0 左 / 1 下 / 2 上 / 3 右） */
	static var EK_SING_DIR:Array<Int> = [0, 1, 2, 3, 2, 0, 1, 2, 3, 0, 1, 2, 3, 2, 0, 1, 2, 3];

	/** 18 个索引的主色 / 描边色（border 恒为白 FFFFFF） */
	static var EK_INNER:Array<Int> = [0xC24B99, 0x00FFFF, 0x12FA05, 0xF9393F, 0x999999, 0xFFFF00,
		0x8B4AFF, 0xFF0000, 0x0033FF, 0xC24B99, 0x00FFFF, 0x12FA05, 0xF9393F, 0x999999, 0xFFFF00,
		0x8B4AFF, 0xFF0000, 0x0033FF];
	static var EK_OUTLINE:Array<Int> = [0x3C1F56, 0x1542B7, 0x0A4447, 0x651038, 0x201E31, 0x993300,
		0x3B177D, 0x660000, 0x000066, 0x3C1F56, 0x1542B7, 0x0A4447, 0x651038, 0x201E31, 0x993300,
		0x3B177D, 0x660000, 0x000066];

	/** 第 lane 列用哪个 EK 索引（表里没有这一档就退回 左/下/上/右） */
	public static function ekIdx(lane:Int):Int
	{
		var n:Int = laneCount();
		if (n < 1 || n > EK_KEYS.length) return ((lane % 4) + 4) % 4;
		var tab:Array<Int> = EK_KEYS[n - 1];
		var i:Int = lane % tab.length;
		if (i < 0) i += tab.length;
		return tab[i];
	}

	public static function ekShape(idx:Int):String
	{
		var i:Int = idx % EK_SHAPE.length;
		if (i < 0) i += EK_SHAPE.length;
		return EK_SHAPE[i];
	}

	public static function ekStrum(idx:Int):String
	{
		var i:Int = idx % EK_STRUM.length;
		if (i < 0) i += EK_STRUM.length;
		return EK_STRUM[i];
	}

	public static function ekAnim(idx:Int):String
	{
		var i:Int = idx % EK_ANIM.length;
		if (i < 0) i += EK_ANIM.length;
		return EK_ANIM[i];
	}

	public static function ekSing(idx:Int):Int
	{
		var i:Int = idx % EK_SING_DIR.length;
		if (i < 0) i += EK_SING_DIR.length;
		return EK_SING_DIR[i];
	}

	public static function ekInner(idx:Int):Int
	{
		var i:Int = idx % EK_INNER.length;
		if (i < 0) i += EK_INNER.length;
		return EK_INNER[i];
	}

	public static function ekOutline(idx:Int):Int
	{
		var i:Int = idx % EK_OUTLINE.length;
		if (i < 0) i += EK_OUTLINE.length;
		return EK_OUTLINE[i];
	}

	/** EK 的自适应缩放：整排宽度超过 600px 就每次 ×0.85，直到塞进去（18K 就是被它压小的） */
	public static function ekScale():Float
	{
		var n:Int = laneCount();
		if (n < 1) return 1.0;
		var s:Float = 1.0;
		var w:Float = objects.Note.swagWidth * n;
		var guard:Int = 0;
		while (w * s > 600.0 && guard < 80)
		{
			s *= 0.85;
			guard++;
		}
		return s;
	}

	/** EK 的列距压缩：6K 起 min(4*(n-4), 8) 像素 */
	public static function ekPad():Float
	{
		var n:Int = laneCount();
		return n >= 6 ? Math.min(4.0 * (n - 4), 8.0) : 0.0;
	}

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

	// ===== v326：原版材质包 + chip 混搭（EK+ 字母那套整套作废）=====
	// 口径：方向列（L/D/U/R）一律用当前材质包的箭头；没有方向的居中列用 chip 的箭头头部，
	// 着色器开着时 chip 列统一灰、方向列照 4K 着色；长条/尾段/接键永远跟材质包。

	public static inline var EK_MIN:Int = 1;
	public static inline var EK_MAX:Int = 9;

	/** 1–3K 与 5–9K 走这套方向序列；4K 与 ≥10K 不套（4K 保持原版，≥10K 全 chip） */
	public static function ekPlacement():Bool
		return on() && lanes >= EK_MIN && lanes <= EK_MAX && lanes != 4;

	/** 每列箭头方向（0 左 / 1 下 / 2 上 / 3 右），索引 = 键数。
	 *  chip 列在这一格里的值只作占位，真正取色见 dirOf()（chip 列按列号 %4 取长条颜色）。 */
	static var LANE_DIR:Array<Array<Int>> = [
		[],
		[0],                         // 1K  [chip]
		[0, 3],                      // 2K  L R
		[0, 2, 3],                   // 3K  L [chip] R
		[0, 1, 2, 3],                // 4K  L D U R（原版，不接管）
		[0, 1, 2, 2, 3],             // 5K  L D [chip] U R
		[0, 2, 3, 0, 1, 3],          // 6K  L U R L D R
		[0, 2, 3, 2, 0, 1, 3],       // 7K  L U R [chip] L D R
		[0, 1, 2, 3, 0, 1, 2, 3],    // 8K  L D U R L D U R
		[0, 1, 2, 3, 2, 0, 1, 2, 3]  // 9K  L D U R [chip] L D U R
	];

	/** 哪些列是 chip 列（true = 用 chip 箭头头部），索引 = 键数 */
	static var CHIP_MASK:Array<Array<Bool>> = [
		[],
		[true],                                             // 1K
		[false, false],                                     // 2K
		[false, true, false],                               // 3K
		[false, false, false, false],                       // 4K
		[false, false, true, false, false],                 // 5K
		[false, false, false, false, false, false],         // 6K
		[false, false, false, true, false, false, false],   // 7K
		[false, false, false, false, false, false, false, false],                                  // 8K
		[false, false, false, false, true, false, false, false, false]                             // 9K
	];

	/** 第 lane 列是不是 chip 列（≥10K 一律是） */
	public static function isChipLane(lane:Int):Bool
	{
		if (!on()) return false;
		if (ekAtlas) return false;                   // v337：EK 模式没有 chip 列，中间是 rombus/circle 索引
		var n:Int = lanes;
		if (n > EK_MAX) return true;                 // 10K 及以上：全 chip
		if (n < 1 || n >= CHIP_MASK.length) return false;
		var tab:Array<Bool> = CHIP_MASK[n];
		if (tab == null || tab.length < 1) return false;
		var i:Int = lane % tab.length;
		if (i < 0) i += tab.length;
		return tab[i];
	}

	/** 第 lane 列的箭头方向（0 左 / 1 下 / 2 上 / 3 右）。
	 *  chip 列没有方向，按列号 %4 返回 —— 只用来定它的长条颜色（1K 紫 / 3K 青 / 5K 绿 / 7K 红 / 9K 紫）。 */
	public static function dirOf(lane:Int):Int
	{
		if (ekAtlas) return ekSing(ekIdx(lane));      // v337：EK 索引直接给方向
		if (isChipLane(lane))
		{
			var d0:Int = lane % 4;
			return d0 < 0 ? d0 + 4 : d0;
		}
		var n:Int = lanes;
		if (n >= 1 && n < LANE_DIR.length)
		{
			var tab:Array<Int> = LANE_DIR[n];
			if (tab != null && tab.length > 0)
			{
				var i:Int = lane % tab.length;
				if (i < 0) i += tab.length;
				return tab[i] % 4;
			}
		}
		var d:Int = lane % 4;
		return d < 0 ? d + 4 : d;
	}

	/** EK 的 Note.lessX：列距再往里叠几个像素（keyCount 索引，5K 及其以下不叠） */
	static var EK_OVERLAP:Array<Float> = [0, 0, 0, 0, 0, 0, 8, 7, 8, 8, 7];

	/** EK 的中缝下标（keyCount 索引）：中滚时这一列之后算右半边 */
	static var EK_SEPARATOR:Array<Int> = [0, 0, 0, 1, 1, 2, 2, 2, 3, 3, 4];

	/** EK 的 Note.xtra：1–3K 窄组的整组右推量（keyCount 索引，1K 150 / 2K 89 / 3K 起 0） */
	static var EK_XTRA:Array<Float> = [0, 150, 89, 0, 0, 0, 0, 0, 0, 0, 0];

	/** EK 的 Note.posRest：整组左移量。我们尺寸恒等于原 4 列，套它会整体偏，故不启用，留档备查 */
	static var EK_POSREST:Array<Float> = [0, 0, 0, 0, 0, 25, 32, 46, 52, 60];

	/** 5–9K 的列距微叠（像素）；其它档返回 0 */
	public static function ekOverlap():Float
	{
		var n:Int = lanes;
		if (n < EK_MIN || n > EK_MAX || n >= EK_OVERLAP.length) return 0;
		return EK_OVERLAP[n];
	}

	/** 当前列距（像素）= swagWidth * 4/n，**所有键数统一**（1–3K 也不再沿用 4K 那一档间距）；
	 *  5–9K 另按 EK 的 lessX 往里叠一点。 */
	public static function lanePitch():Float
	{
		var n:Int = laneCount();
		if (n < 1) n = 1;
		// v337：EK 模式 = 单键宽 × 自适应缩放 − padding（6K 起 min(4*(n-4),8)）
		if (ekOn()) return objects.Note.swagWidth * ekScale() - ekPad();
		return objects.Note.swagWidth * (4.0 / n) - ekOverlap();
	}

	/** 单颗箭头的实际宽度（n<4 不缩，仍按原 4K 尺寸）。
	 *  v336：列距已经改成 4/n，跟「箭头多大」脱钩了，长条定位和喷溅偏移必须改吃这个值。 */
	public static function noteW():Float
	{
		if (ekOn()) return objects.Note.swagWidth * ekScale();
		return objects.Note.swagWidth * arrowScale();
	}

	/** chip 灰化的亮度（0–255）。chip 的圆形遮罩三通道之和恒为 1（实测 1.000±0.001），
	 *  所以令 R=G=B=此值，着色器乘出来的就是纯灰 —— 不用烤灰图，运行时算。 */
	public static inline var CHIP_GRAY_LEVEL:Int = 0xDD;

	public static function chipGrayColor():Int
		return 0xFF000000 | (CHIP_GRAY_LEVEL << 16) | (CHIP_GRAY_LEVEL << 8) | CHIP_GRAY_LEVEL;

	/** 1–3K 的整组右推量；其它档返回 0 */
	public static function ekXtra():Float
	{
		var n:Int = lanes;
		if (!ekPlacement() || n < 0 || n >= EK_XTRA.length) return 0;
		return EK_XTRA[n];
	}

	/** 中滚分界：EK 档用它的 separator，其它档沿用「列数一半」的老算法 */
	public static function separatorIndex():Int
	{
		var n:Int = laneCount();
		if (ekPlacement() && n < EK_SEPARATOR.length) return EK_SEPARATOR[n] + 1;   // EK 判的是 i > separator，我们调用点是 >=，故 +1
		return Std.int(n * 0.5);
	}

	/** EK+ 的「唱歌动作」表：每列唱哪个方向（0 左 / 1 下 / 2 上 / 3 右），索引 = 键数。
	 *  这就是从 EK 搬过来的那套动作——箭头图形怎么摆是一回事，角色张嘴唱哪个方向是另一回事，
	 *  EK 的 8K 就特意把第二段排成 左 上 下 右，跟箭头顺序不一样。 */
	static var EK_SING:Array<Array<Int>> = [
		[],
		[2],                          // 1K：唱 UP
		[0, 3],                       // 2K
		[0, 2, 3],                    // 3K
		[0, 1, 2, 3],                 // 4K
		[0, 1, 2, 2, 3],              // 5K
		[0, 2, 3, 0, 1, 3],           // 6K
		[0, 2, 3, 2, 0, 1, 3],        // 7K
		[0, 2, 1, 3, 0, 1, 2, 3],     // 8K：EK 原表（第二段 左 上 下 右）
		[0, 1, 2, 3, 2, 0, 1, 2, 3],  // 9K
		[0, 1, 2, 3, 2, 2, 0, 1, 2, 3]// 10K：中段两列都唱 UP
	];

	/** 第 lane 列的接键方向名（LEFT/DOWN/UP/RIGHT）；chip 列按 dirOf 给一个方向兜底 */
	public static function strumName(lane:Int):String
	{
		var d:Int = dirOf(lane) % 4;
		if (d < 0) d += 4;
		return ['LEFT', 'DOWN', 'UP', 'RIGHT'][d];
	}

	/** 着色器是否开着（多 K 的色彩开关就是系统那条「无着色器渲染」） */
	public static function useShader():Bool
		return ClientPrefs.data == null || !ClientPrefs.data.noteNoShader;

	/** 玩家是不是还在用原版默认材质包（noteSkins/NOTE_assets） */
	public static function packIsDefault():Bool
	{
		var cp = ClientPrefs.data;
		if (cp == null) return true;
		return cp.noteSkin == ClientPrefs.defaultData.noteSkin;
	}

	/** chip 列什么时候用「灰版」图集：只在**下落 Note** 上灰。
	 *  接键（StrumNote）永远用 chip 原色 + 正常着色，跟 4K 箭头同一套颜色。 */
	public static function chipGrayOn():Bool
		return on() && chipGrayFound;

	/** chip 列箭头该挂哪套图集的后缀：
	 *   - 着色器开着 → chip 列统一渲染成灰色（优先 chip-gray，缺图退回 chip）
	 *   - 无着色器   → chip 自己的原色 */
	/** 下落 Note 的 chip 列：灰版（缺图退回原色 chip） */
	public static function chipNotePostfix():String
		return chipGrayOn() ? '-' + CHIP_GRAY_SKIN : '-' + CHIP_SKIN;

	/** 接键（StrumNote）的 chip 列：原色 chip，照 4K 箭头正常着色，不灰 */
	public static function chipStrumPostfix():String
		return '-' + CHIP_SKIN;

	/** 顶点色（无着色器路径专用）：
	 *   ≤9K：原色，不上色（材质包/chip 自带颜色）；
	 *   ≥10K：按列号循环 4K 主色，让多列能分清。 */
	public static function laneTint(lane:Int):Int
	{
		if (!on() || ClientPrefs.data == null) return 0xFFFFFFFF;
		if (ekAtlas) return 0xFFFFFFFF;               // v337：EK 的遮罩必须走着色器，不上顶点色
		if (useShader()) return 0xFFFFFFFF;
		if (laneCount() <= EK_MAX) return 0xFFFFFFFF;
		var arr:Array<flixel.util.FlxColor> = ClientPrefs.data.arrowRGB[dirOf(lane) % 4];
		if (arr == null || arr.length < 1) return 0xFFFFFFFF;
		return arr[0];
	}

	/** 第 lane 列该用的颜色/图形索引（0 紫左 / 1 青下 / 2 绿上 / 3 红右）。
	 *  v330：多 K 下方向由 LANE_DIR 决定，颜色也必须跟着同一个方向走，
	 *  否则会出现「上箭头画成右箭头 / 右箭头画成左箭头」这种接键与 Note 对不上的错位。 */
	public static function colorIdx(lane:Int):Int
	{
		if (on()) return dirOf(lane) % 4;
		var i:Int = Std.int(Math.abs(lane));
		return i % 4;
	}

	/** 角色演唱方向（0 左 / 1 下 / 2 上 / 3 右）：
	 *  v333：优先用 EK 那张 EK_SING 表；表里没有这一档（或没开多 K）就退回列方向。 */
	public static function singDir(lane:Int):Int
	{
		if (ekOn()) return ekSing(ekIdx(lane));        // v337：4 向图形照索引，rombus/circle 用 EK 表的 sing
		var n:Int = lanes;
		if (on() && n >= 1 && n < EK_SING.length)
		{
			var tab:Array<Int> = EK_SING[n];
			if (tab != null && tab.length > 0) return tab[Std.int(Math.abs(lane)) % tab.length] % 4;
		}
		if (on() && n >= EK_SING.length)
		{
			var tab2:Array<Int> = EK_SING[EK_SING.length - 1];
			if (tab2 != null && tab2.length > 0) return tab2[Std.int(Math.abs(lane)) % tab2.length] % 4;
		}
		return dirOf(lane) % 4;
	}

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
	/** 整组居中偏移（像素）：让 n 列整体落在原 4 列那段宽度的正中间。
	 *  v336：列距改成 4/n 之后，原来那套「(4-n)*0.5 个 swag」的近似值就不准了，
	 *  直接按「4 列宽 - (n-1 个列距 + 一颗箭头宽)」算一半，任何键数都严格居中。 */
	public static function centerShift():Float
	{
		var n:Int = laneCount();
		if (n < 1) n = 1;
		return (objects.Note.swagWidth * 4.0 - (lanePitch() * (n - 1) + noteW())) * 0.5;
	}

	public static inline function forceSkin():Bool
		return on();

	/** v326：多 K 不再强制关着色器 —— 关不关由系统的「无着色器渲染」决定（见 useShader()） */
	public static inline function forceNoShader():Bool
		return on() && !useShader();

	/** chip 箭头图集（原色 / 灰版），relative 到 noteSkins/ */
	public static inline var CHIP_SKIN:String = 'chip';
	public static inline var CHIP_GRAY_SKIN:String = 'chip-gray';
	/** chip 原色图集是否在包里 */
	public static var chipFound:Bool = false;
	/** chip 灰版图集是否在包里 */
	public static var chipGrayFound:Bool = false;

	/** 多 K 下该挂的皮肤后缀：跟玩家自己选的材质包走（chip / future / 原版都不拦） */
	public static function skinPostfix():String
	{
		if (ekAtlas) return '';                       // v337：EK 图集自带全部帧，不叠玩家包后缀
		var cp = ClientPrefs.data;
		if (cp == null) return '';
		if (cp.noteSkin == ClientPrefs.defaultData.noteSkin) return '';
		return '-' + cp.noteSkin.trim().toLowerCase().replace(' ', '_');
	}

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

	/** chip 两套图集是否存在（缺了只影响 chip 列的长相，不影响方向列） */
	public static function checkSkin():Bool
	{
		var base:String = 'images/' + objects.Note.defaultNoteSkin;
		ekAtlas = Paths.fileExists(base + '-ek.png', AssetType.IMAGE);   // v337：NOTE_assets-ek = EK 图集
		chipFound = Paths.fileExists(base + '-' + CHIP_SKIN + '.png', AssetType.IMAGE);
		chipGrayFound = Paths.fileExists(base + '-' + CHIP_GRAY_SKIN + '.png', AssetType.IMAGE);
		skinFound = chipFound;
		if (ekAtlas) trace('[MultiK] EK 图集已启用（' + base + '-ek.png）：键位/配色/列距按 EK 的 extrakeys 表');
		else if (!chipFound) trace('[MultiK] 找不到 ' + base + '-' + CHIP_SKIN + '.png，chip 列退回原皮肤');
		else if (!chipGrayFound) trace('[MultiK] 找不到 ' + base + '-' + CHIP_GRAY_SKIN + '.png，着色器模式下 chip 列用原色 chip + 灰顶点色兜底');
		return chipFound || chipGrayFound;
	}
}
