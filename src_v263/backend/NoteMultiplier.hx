package backend;

import haxe.Json;
import haxe.ds.Vector;

/**
 * v263：假物量（Change Note Multiplier）预演。
 *
 * 目标：开局就把「按倍率展开后的总物量」算出来当分母，而不是像 B 方案那样
 *       开局显示真值、播到一半再往上加。
 *
 * 三条硬约束（用户已定）：
 *   1. 必须扫一遍 —— 但只在运行时扫，结果只放内存，**不写 .hcc**；
 *   2. 不介入 .hcc 格式，v5 / v6 / v7 保持原样，不需要升 v8；
 *   3. 数据来源用**独立命名的 JSON**：mods/<mod>/data/<歌曲目录>/noteMultiplier.json，
 *      引擎固定认这个名字；没有这个文件就是真实物量（不做隐式回退）。
 *
 * v307 两处改动：
 *   A) 假物量「不生效」的根因 —— 原来整段预演被 `ChartCache.active` 挡着，
 *      而 active 只有走「流式 JSON 缓存」的大谱面才为 true，普通谱面永远进不来。
 *      现在时间轴改成两级回退：有 ChartCache 整表就扫表；没有表就直接扫 unspawnNotes
 *      （generateSong 已经建好的音符队列，时间/阵营都在对象上）。
 *   B) 倍率串按侧拆成三套：all（全部）/ player（我方）/ opponent（对方）。
 *      JSON 可以是数组（= 全部，旧写法继续有效），也可以是对象：
 *        {"all":[[t,"1010"]], "player":[[t,"12"]], "opponent":[[t,"22"]]}
 *      某侧同时有专有串与 all 时，**专有串优先**，且该侧音符不消耗 all 的位。
 *
 * 扫描算法：times（音符时间，毫秒，已升序）× 各套 entries（倍率事件时间，毫秒，已升序）
 *           双指针合并，每颗音符取当前倍率串的一位，累加。
 *           逐位轮换：索引到串尾就归零重来；切换事件时索引重置。
 *           事件之后的音符继续沿用最后一段串（倍率是持续状态）。
 *
 * 倍率规则未定：JSE 的仓库已经 404，确切规则拿不到。
 * 目前按「该位数字就是倍率，0 按 1 处理（不吞物量），9 封顶」实现，
 * 规则全部集中在 mulOf() 一处 —— 以后拿到 JSE 源码只改这一个函数。
 */
class NoteMultiplier
{
	/** 引擎固定认这个文件名（功能命名）。用户要求与 events.json 区分开。 */
	public static var fileName:String = 'noteMultiplier.json';

	/** v307：三套倍率事件，每套都是 {t:Float(毫秒), seq:String}，按 t 升序 */
	public static var entriesAll:Array<Dynamic> = [];
	public static var entriesPlayer:Array<Dynamic> = [];
	public static var entriesOpp:Array<Dynamic> = [];

	/** 旧代码兼容：等同 entriesAll */
	public static var entries:Array<Dynamic> = [];

	public static var fakeTotal:Int = 0;
	public static var fakePlayer:Int = 0;
	public static var fakeOpp:Int = 0;

	/** 预演完成且确实算出了东西（HUD 用它决定要不要走假物量口径） */
	public static var ready:Bool = false;

	/** 'json' = 读的 noteMultiplier.json；'events' = 回退 ChartCache.events；'' = 没有 */
	public static var source:String = '';

	/** v307：这一次是用哪条时间轴算出来的 —— 'table'（ChartCache 表）/ 'notes'（unspawnNotes） */
	public static var mode:String = '';

	/** 诊断信息：每次 load/preset 都会写进 noteMultiplier.log（游戏根目录），排查「没生效」用 */
	public static var diag:String = '';

	public static function reset():Void
	{
		entriesAll = [];
		entriesPlayer = [];
		entriesOpp = [];
		entries = [];
		fakeTotal = 0;
		fakePlayer = 0;
		fakeOpp = 0;
		ready = false;
		source = '';
		mode = '';
	}

	/** 倍率规则（唯一入口）。d = 串里该位的数字 0-9。 */
	inline static function mulOf(d:Int):Int
	{
		if (d <= 0) return 1;   // 0 位不吞物量，按 1 倍算
		return d > 9 ? 9 : d;
	}

	/**
	 * 读倍率事件。
	 * @param songFolder 歌曲目录名（mods/<mod>/data/<songFolder>/noteMultiplier.json）
	 */
	static function tryReadPath(p:String):String
	{
		#if sys
		try
		{
			if (sys.FileSystem.exists(p)) return sys.io.File.getContent(p);
		}
		catch (e:Dynamic) {}
		try
		{
			if (sys.FileSystem.exists('mods/' + p)) return sys.io.File.getContent('mods/' + p);
		}
		catch (e:Dynamic) {}
		#end
		return null;
	}

	static function writeLog():Void
	{
		#if sys
		try sys.io.File.saveContent('noteMultiplier.log', diag) catch (e:Dynamic) {}
		#end
	}

	public static function load(songFolder:String):Bool
	{
		entriesAll = [];
		entriesPlayer = [];
		entriesOpp = [];
		entries = [];
		source = '';
		diag = 'NoteMultiplier v307\nsongFolder=' + songFolder + '\n';

		var cands:Array<String> = [];
		var curMod:String = '';
		#if MODS_ALLOWED
		curMod = Mods.currentModDirectory;
		#end
		if (curMod != null && curMod.length > 0)
		{
			cands.push('mods/' + curMod + '/data/' + songFolder + '/' + fileName);
			cands.push('mods/' + curMod + '/' + fileName);
			cands.push('mods/' + curMod + '/songs/' + songFolder + '/' + fileName);
		}
		cands.push('mods/data/' + songFolder + '/' + fileName);
		cands.push('mods/' + songFolder + '/' + fileName);
		cands.push('mods/' + songFolder + '/data/' + songFolder + '/' + fileName);
		cands.push('mods/songs/' + songFolder + '/' + fileName);
		cands.push('mods/cache/' + songFolder + '/' + fileName);

		var raw:String = null;
		for (c in cands)
		{
			var got:String = tryReadPath(c);
			diag += (got == null ? 'MISS ' : 'HIT  ') + c + '\n';
			if (got != null && raw == null) raw = got;
		}

		if (raw == null)
		{
			diag += 'RESULT: no file found\n';
			writeLog();
			return false;
		}

		if (!parseJson(raw))
		{
			diag += 'RESULT: parse failed (' + raw.length + 'B)\n';
			writeLog();
			return false;
		}
		source = 'json';
		entries = entriesAll;

		// 说明：这里**故意不做 events 回退** —— 要显式控制，有 noteMultiplier.json 才走假物量。
		// 想改成「直接用 .hcc 里自带的 Change Note Multiplier」，把下面两行打开即可：
		// if (entriesAll.length + entriesPlayer.length + entriesOpp.length < 1 && parseEvents()) source = 'events';

		if (entriesAll.length + entriesPlayer.length + entriesOpp.length < 1)
		{
			diag += 'RESULT: no multiplier entries\n';
			writeLog();
			return false;
		}

		sortEntries(entriesAll);
		sortEntries(entriesPlayer);
		sortEntries(entriesOpp);

		diag += 'ENTRIES all=' + entriesAll.length + ' player=' + entriesPlayer.length
			+ ' opp=' + entriesOpp.length + '\n';
		return true;
	}

	static function sortEntries(a:Array<Dynamic>):Void
	{
		if (a == null || a.length < 2) return;
		a.sort(function(x:Dynamic, y:Dynamic):Int
		{
			var at:Float = x.t;
			var bt:Float = y.t;
			return at < bt ? -1 : (at > bt ? 1 : 0);
		});
	}

	static function fieldOr(obj:Dynamic, names:Array<String>):Dynamic
	{
		for (n in names)
			if (Reflect.hasField(obj, n) && Reflect.field(obj, n) != null) return Reflect.field(obj, n);
		return null;
	}

	/** 支持这些写法：
	 *   1) [[66782.6, "1010..."], ...]                              —— 全部（旧写法，仍有效）
	 *   2) {"events": [[66782.6, [["Change Note Multiplier","1010...",""]]], ...]}
	 *   3) {"song": {"events": [ ...同 2... ]}}                     —— 直接拿谱面事件文件改名也行
	 *   4) v307 新增按侧拆开：
	 *      {"all":[[t,"1010"]], "player":[[t,"12"]], "opponent":[[t,"22"]]}
	 *      也认 both/total、p、o 这些别名；某一套可以省略。
	 */
	static function parseJson(raw:String):Bool
	{
		var d:Dynamic = null;
		try d = Json.parse(raw) catch (e:Dynamic) { return false; }
		if (d == null) return false;

		var root:Dynamic = d;
		if (!Std.isOfType(root, Array) && Reflect.hasField(root, 'song') && Reflect.field(root, 'song') != null)
			root = Reflect.field(root, 'song');

		// --- 位置 1：按侧拆开的对象写法 ---
		if (!Std.isOfType(root, Array))
		{
			var got:Bool = false;
			var a:Dynamic = fieldOr(root, ['all', 'both', 'total']);
			var p:Dynamic = fieldOr(root, ['player', 'p', 'bf']);
			var o:Dynamic = fieldOr(root, ['opponent', 'o', 'dad']);
			if (Std.isOfType(a, Array) && fillEntries(cast a, entriesAll)) got = true;
			if (Std.isOfType(p, Array) && fillEntries(cast p, entriesPlayer)) got = true;
			if (Std.isOfType(o, Array) && fillEntries(cast o, entriesOpp)) got = true;
			if (got) return true;
		}

		// --- 位置 2：旧的「整条都算全部」写法 ---
		var arr:Dynamic = root;
		if (!Std.isOfType(arr, Array) && Reflect.hasField(arr, 'events')) arr = Reflect.field(arr, 'events');
		if (!Std.isOfType(arr, Array)) return false;
		return fillEntries(cast arr, entriesAll);
	}

	/** 把一个事件数组塞进某一套，返回是否至少塞进一条 */
	static function fillEntries(arr:Array<Dynamic>, out:Array<Dynamic>):Bool
	{
		var before:Int = out.length;
		for (item in arr)
		{
			if (!Std.isOfType(item, Array)) continue;
			var a:Array<Dynamic> = cast item;
			if (a.length < 2) continue;

			var t:Float = Std.parseFloat(Std.string(a[0]));
			if (Math.isNaN(t)) continue;

			var p2:Dynamic = a[1];
			var seq:String = null;
			if (Std.isOfType(p2, String))
				seq = cast p2;
			else if (Std.isOfType(p2, Array))
			{
				for (sub in cast(p2, Array<Dynamic>))
				{
					if (!Std.isOfType(sub, Array)) continue;
					var sa:Array<Dynamic> = cast sub;
					if (sa.length < 2) continue;
					if (Std.string(sa[0]) == 'Change Note Multiplier')
					{
						seq = Std.string(sa[1]);
						break;
					}
				}
			}

			if (seq == null || seq.length < 1 || seq == 'null') continue;
			out.push({t: t, seq: seq});
		}
		return out.length > before;
	}

	/** 回退：.hcc 里已经带了 events（v5 起就写进去了，不额外读盘） */
	static function parseEvents():Bool
	{
		var ev:Array<Dynamic> = ChartCache.events;
		if (ev == null || ev.length < 1) return false;

		for (item in ev)
		{
			if (!Std.isOfType(item, Array)) continue;
			var a:Array<Dynamic> = cast item;
			if (a.length < 2) continue;

			var t:Float = Std.parseFloat(Std.string(a[0]));
			if (Math.isNaN(t)) continue;

			var subs:Dynamic = a[1];
			if (!Std.isOfType(subs, Array)) continue;

			for (sub in cast(subs, Array<Dynamic>))
			{
				if (!Std.isOfType(sub, Array)) continue;
				var sa:Array<Dynamic> = cast sub;
				if (sa.length < 2) continue;
				if (Std.string(sa[0]) != 'Change Note Multiplier') continue;
				var seq:String = Std.string(sa[1]);
				if (seq.length < 1 || seq == 'null') continue;
				entriesAll.push({t: t, seq: seq});
				break;
			}
		}
		return entriesAll.length > 0;
	}

	/**
	 * 双指针预演：算出整首按倍率展开后的总物量，并按侧拆开。
	 * 时间轴两级回退（v307）：
	 *   a) ChartCache 整表（packs / times 非空）—— 大谱面走流式缓存时用它，最省；
	 *   b) unspawnNotes —— generateSong 已经建好的音符队列，普通谱面靠它，
	 *      不再要求 ChartCache.active（原来正是这个条件把普通谱面的假物量全挡掉了）。
	 * @param oppChartPlay 玩家是否在打对手谱面（决定哪一侧算「我方」）
	 * @param fallbackNotes 传 PlayState.unspawnNotes；表不可用时扫它
	 */
	public static function preset<T>(oppChartPlay:Bool, fallbackNotes:Array<T> = null):Bool
	{
		fakeTotal = 0;
		fakePlayer = 0;
		fakeOpp = 0;
		ready = false;
		mode = '';

		if (entriesAll.length + entriesPlayer.length + entriesOpp.length < 1)
		{
			diag += 'PRESET: no entries\n';
			writeLog();
			return false;
		}

		var ok:Bool = false;
		if (ChartCache.hasTable())
		{
			mode = 'table';
			ok = sweepTable(oppChartPlay);
		}
		if (!ok && fallbackNotes != null && fallbackNotes.length > 0)
		{
			mode = 'notes';
			fakeTotal = 0;
			fakePlayer = 0;
			fakeOpp = 0;
			ok = sweepNotes(oppChartPlay, fallbackNotes);
		}

		if (!ok)
		{
			diag += 'PRESET: no time axis (table=' + ChartCache.hasTable()
				+ ' chunked=' + ChartCache.isChunked()
				+ ' notes=' + (fallbackNotes == null ? -1 : fallbackNotes.length) + ')\n';
			mode = '';
			writeLog();
			return false;
		}

		ready = true;
		diag += 'PRESET(' + mode + ') total=' + fakeTotal + ' player=' + fakePlayer + ' opp=' + fakeOpp + '\n';
		writeLog();
		return true;
	}

	/** 走 ChartCache 整表 */
	static function sweepTable(oppChartPlay:Bool):Bool
	{
		var packs:Vector<Int> = ChartCache.packs;
		var times:Vector<Int> = ChartCache.times;
		if (packs == null || times == null) return false;

		var n:Int = ChartCache.total;
		if (n < 1) return false;

		var tAll:Track = new Track(entriesAll);
		var tP:Track = new Track(entriesPlayer);
		var tO:Track = new Track(entriesOpp);

		var i:Int = 0;
		while (i < n)
		{
			var tt:Float = times[i];
			tAll.feed(tt);
			tP.feed(tt);
			tO.feed(tt);

			var p:Int = packs[i];
			var mustSide:Bool = (p & (1 << 13)) != 0;
			var isPlayer:Bool = (mustSide != oppChartPlay);

			// v308：我方陷阱箭头不进物量（对手侧照算）
			if (isPlayer && ChartCache.isPlayerTrapPack(p))
			{
				i++;
				continue;
			}

			var m:Int;
			if (isPlayer) m = tP.has() ? tP.take() : tAll.take();
			else m = tO.has() ? tO.take() : tAll.take();

			if (isPlayer) fakePlayer += m;
			else fakeOpp += m;
			fakeTotal += m;
			i++;
		}
		return true;
	}

	/** 走 unspawnNotes（只数「长条头」，长条段是运行时生成的，不计入物量） */
	static function sweepNotes<T>(oppChartPlay:Bool, list:Array<T>):Bool
	{
		var tAll:Track = new Track(entriesAll);
		var tP:Track = new Track(entriesPlayer);
		var tO:Track = new Track(entriesOpp);

		var n:Int = list.length;
		var prevT:Float = -1e18;
		var counted:Int = 0;
		var i:Int = 0;
		while (i < n)
		{
			var nt:Dynamic = cast list[i];
			i++;
			if (nt == null) continue;

			// 长条段（isSustainNote）不是独立物量，跳过
			var isSus:Bool = Reflect.hasField(nt, 'isSustainNote') ? (nt.isSustainNote == true) : false;
			if (isSus) continue;

			var tt:Float = nt.strumTime;
			// 容忍轻微乱序（同节内 JSON 顺序不保证严格升序）：时间只进不退，倍率位不回头
			if (tt < prevT) tt = prevT;
			prevT = tt;

			tAll.feed(tt);
			tP.feed(tt);
			tO.feed(tt);

			var mustPress:Bool = Reflect.hasField(nt, 'mustPress') ? (nt.mustPress == true) : true;
			var isPlayer:Bool = (mustPress != oppChartPlay);

			// v308：我方陷阱箭头不进物量（对手侧照算）
			if (isPlayer && ClientPrefs.data.skipTrapNotes)
			{
				var tname:String = Reflect.hasField(nt, 'noteType') ? Std.string(nt.noteType) : '';
				if (ChartCache.isTrapName(tname)) continue;
			}

			var m:Int;
			if (isPlayer) m = tP.has() ? tP.take() : tAll.take();
			else m = tO.has() ? tO.take() : tAll.take();

			if (isPlayer) fakePlayer += m;
			else fakeOpp += m;
			fakeTotal += m;
			counted++;
		}
		return counted > 0;
	}

	/** 给日志/调试用的一行摘要 */
	public static function describe():String
	{
		if (!ready) return 'no multiplier';
		return source + '(' + mode + '): all ' + entriesAll.length + ' / P ' + entriesPlayer.length
			+ ' / O ' + entriesOpp.length + ' entries, total ' + fakeTotal
			+ ' (P ' + fakePlayer + ' / O ' + fakeOpp + ')';
	}
}

/** 单套倍率串的游标：吃事件、取一位、循环。
 *  Haxe 不允许嵌套类，所以放在模块级；倍率规则与 NoteMultiplier.mulOf 保持一致。 */
private class Track
{
	public var list:Array<Dynamic>;
	public var ei:Int = 0;
	public var seq:String = '';
	public var len:Int = 0;
	public var idx:Int = 0;

	public function new(list:Array<Dynamic>)
	{
		this.list = list;
	}

	inline public function feed(t:Float):Void
	{
		var n:Int = (list == null) ? 0 : list.length;
		while (ei < n)
		{
			var et:Float = list[ei].t;
			if (et > t) break;
			seq = list[ei].seq;
			len = seq.length;
			idx = 0;
			ei++;
		}
	}

	inline public function take():Int
	{
		if (len <= 0) return 1;
		var c:Null<Int> = seq.charCodeAt(idx);
		var d:Int = (c == null) ? 1 : (c - 48);
		// 与 NoteMultiplier.mulOf 同规则：0 位按 1，9 封顶
		var m:Int = (d <= 0) ? 1 : (d > 9 ? 9 : d);
		idx++;
		if (idx >= len) idx = 0;
		return m;
	}

	inline public function has():Bool return len > 0;
}
