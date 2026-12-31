package backend;

import haxe.Json;
import haxe.ds.Vector;

/**
 * v263：假物量（Change Note Multiplier）预演。
 *
 * 目标：开局就把「按倍率展开后的总物量」算出来当分母，而不是开局显示真值、播到一半再往上加。
 *
 * 三条硬约束（用户已定）：
 *   1. 必须扫一遍 —— 但只在运行时扫，结果只放内存，**不写 .hcc**；
 *   2. 不介入 .hcc 格式，v5 / v6 / v7 保持原样，不需要升 v8；
 *   3. 数据来源用**独立命名的 JSON**：mods/<mod>/data/<歌曲目录>/noteMultiplier.json，
 *      引擎固定认这个名字；没有这个文件就是真实物量。
 *
 * v307：假物量「不生效」的根因 —— 原来整段预演被 ChartCache.active 挡着。现在两级回退：
 *       有 ChartCache 整表就扫表；没有表就直接扫 unspawnNotes。倍率串按侧拆 all/player/opponent。
 *
 * v308：我方陷阱箭头（按 noteType 名，见 ChartCache.trapNames）不计入物量，对手侧照算。
 *
 * v310（本版重点）：**分子也要乘**。以前只把分母放大，命中数还是一颗 +1，永远追不上分母，
 *       表现就是「能统计到假物量，但统计不全、用不了」。现在：
 *         - 每颗音符在生成时就把自己的倍率记在 Note.noteMul 上（运行时按时间顺序吃事件）；
 *         - 命中时 songHits / songNotes / v252Hits / oppHits / totalPlayed / perfects 都 += noteMul；
 *         - 超级性能模式的批量结算按段求和（sumMul），不再按颗 +1；
 *         - combo 仍然 +1（连击是颗数，不是物量）。
 */
class NoteMultiplier
{
	/** 引擎固定认这个文件名（功能命名）。用户要求与 events.json 区分开。 */
	public static var fileName:String = 'noteMultiplier.json';

	/** 三套倍率事件，每套都是 {t:Float(毫秒), seq:String}，按 t 升序 */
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

	/** 这一次是用哪条时间轴算出来的 —— 'table'（ChartCache 表）/ 'notes'（unspawnNotes） */
	public static var mode:String = '';

	/** 诊断信息：每次 load/preset 都会写进 noteMultiplier.log（游戏根目录），排查「没生效」用 */
	public static var diag:String = '';

	// ===== v310：运行时倍率分配（生成音符时按时间顺序吃事件）=====
	static var rtP:Side = null;
	static var rtO:Side = null;
	public static var runtimeReady:Bool = false;

	// ===== v310：超性批量结算用的分段（预演时顺手建好）=====
	static var segP:Array<Dynamic> = [];
	static var segO:Array<Dynamic> = [];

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
		rtP = null;
		rtO = null;
		runtimeReady = false;
		segP = [];
		segO = [];
	}

	/** 倍率规则（唯一入口）。d = 串里该位的数字 0-9。 */
	public static function mulOf(d:Int):Int
	{
		if (d <= 0) return 1;   // 0 位不吞物量，按 1 倍算
		return d > 9 ? 9 : d;
	}

	/** 一个周期（串走完一遍）的倍率合计，给按段求和用 */
	public static function cycleCost(seq:String):Int
	{
		if (seq == null) return 0;
		var r:Int = 0;
		var i:Int = 0;
		while (i < seq.length)
		{
			r += mulOf(seq.charCodeAt(i) - 48);
			i++;
		}
		return r;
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
		diag = 'NoteMultiplier v310\nsongFolder=' + songFolder + '\n';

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
		// v310：原版歌曲（assets/data）也要能找到，以前只搜 mods，内置歌永远「没生效」
		cands.push('assets/data/' + songFolder + '/' + fileName);
		cands.push('assets/shared/data/' + songFolder + '/' + fileName);
		cands.push(songFolder + '/' + fileName);
		cands.push(fileName);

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
	 *   4) 按侧拆开：{"all":[[t,"1010"]], "player":[[t,"12"]], "opponent":[[t,"22"]]}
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

	/**
	 * 预演：算出整首按倍率展开后的总物量，并按侧拆开；同时把两侧的「分段表」建好，
	 * 供超级性能模式的批量结算按段求和。
	 * 时间轴两级回退（v307）：a) ChartCache 整表；b) unspawnNotes。
	 */
	public static function preset<T>(oppChartPlay:Bool, fallbackNotes:Array<T> = null):Bool
	{
		fakeTotal = 0;
		fakePlayer = 0;
		fakeOpp = 0;
		ready = false;
		mode = '';
		segP = [];
		segO = [];

		if (entriesAll.length + entriesPlayer.length + entriesOpp.length < 1)
		{
			diag += 'PRESET: no entries\n';
			writeLog();
			return false;
		}

		var sw:Sweeper = new Sweeper();
		var ok:Bool = false;
		if (ChartCache.hasTable())
		{
			mode = 'table';
			ok = sweepTable(oppChartPlay, sw);
		}
		if (!ok && fallbackNotes != null && fallbackNotes.length > 0)
		{
			mode = 'notes';
			sw = new Sweeper();
			ok = sweepNotes(oppChartPlay, fallbackNotes, sw);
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

		fakePlayer = sw.sidePlayer.sum;
		fakeOpp = sw.sideOpp.sum;
		fakeTotal = fakePlayer + fakeOpp;
		segP = sw.sidePlayer.segs;
		segO = sw.sideOpp.segs;

		// 运行时分配用的独立游标（不能被预演吃掉的进度影响）
		beginRuntime();

		ready = true;
		diag += 'PRESET(' + mode + ') total=' + fakeTotal + ' player=' + fakePlayer + ' opp=' + fakeOpp
			+ ' segs=' + segP.length + '/' + segO.length + '\n';
		writeLog();
		return true;
	}

	/** 走 ChartCache 整表 */
	static function sweepTable(oppChartPlay:Bool, sw:Sweeper):Bool
	{
		var packs:Vector<Int> = ChartCache.packs;
		var times:Vector<Int> = ChartCache.times;
		if (packs == null || times == null) return false;

		var n:Int = ChartCache.total;
		if (n < 1) return false;

		var i:Int = 0;
		while (i < n)
		{
			var tt:Float = times[i];
			var p:Int = packs[i];
			i++;

			var mustSide:Bool = (p & (1 << 13)) != 0;
			var isPlayer:Bool = (mustSide != oppChartPlay);
			// v308：我方陷阱箭头不进物量（对手侧照算）。isPlayerTrapPack 内部已按 mustPress 位判定
			var isTrap:Bool = ChartCache.isPlayerTrapPack(p);

			sw.advance(tt, isPlayer, isTrap);
		}
		return true;
	}

	/** 走 unspawnNotes（只数「长条头」，长条段是运行时生成的，不计入物量） */
	static function sweepNotes<T>(oppChartPlay:Bool, list:Array<T>, sw:Sweeper):Bool
	{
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
			// 容忍轻微乱序：时间只进不退
			if (tt < prevT) tt = prevT;
			prevT = tt;

			var mustPress:Bool = Reflect.hasField(nt, 'mustPress') ? (nt.mustPress == true) : true;
			var isPlayer:Bool = (mustPress != oppChartPlay);

			// v308：我方陷阱箭头不进物量
			var isTrap:Bool = false;
			if (isPlayer && ClientPrefs.data.skipTrapNotes)
			{
				var tname:String = Reflect.hasField(nt, 'noteType') ? Std.string(nt.noteType) : '';
				if (ChartCache.isTrapName(tname)) isTrap = true;
			}

			sw.advance(tt, isPlayer, isTrap);
			counted++;
		}
		return counted > 0;
	}

	// ===== v310：运行时（生成音符时）分配倍率 =====

	public static function beginRuntime():Void
	{
		rtP = new Side(entriesPlayer, entriesAll);
		rtO = new Side(entriesOpp, entriesAll);
		runtimeReady = true;
	}

	/**
	 * 这颗音符的倍率。调用顺序必须与谱面时间顺序一致（generateSong / 缓存懒生成都是这个顺序）。
	 * @param isPlayer 是否玩家侧（mustPress 已经按 oppChartPlay 换过边）
	 * @param t 音符时间（毫秒）
	 * @param isTrap 我方陷阱箭头（不消耗倍率位，恒 1）
	 */
	public static function nextMul(isPlayer:Bool, t:Float, isTrap:Bool = false):Int
	{
		if (!ready || !runtimeReady) return 1;
		var s:Side = isPlayer ? rtP : rtO;
		if (s == null) return 1;
		s.feed(t);
		if (isTrap) return 1;
		return s.take();
	}

	/**
	 * v315：真正的病根 —— generateSong() 在 preset() 之前跑，那一刻 ready 还是 false，
	 * nextMul() 全返回 1，于是每颗音符的 noteMul 都是 1：分母放大了、分子还是 +1，
	 * 表现就是「假物量不生效 / 统计不全」。
	 * 这里在预演完成之后，按时间顺序给已经建好的音符重新分配一次倍率（幂等，可重复调用）。
	 */
	public static function applyToNotes<T>(list:Array<T>):Int
	{
		if (!ready || list == null || list.length < 1) return 0;

		var idxs:Array<Int> = [];
		var times:Array<Float> = [];
		var i:Int = 0;
		while (i < list.length)
		{
			var nt:Dynamic = cast list[i];
			if (nt != null)
			{
				var isSus:Bool = Reflect.hasField(nt, 'isSustainNote') ? (nt.isSustainNote == true) : false;
				if (!isSus)
				{
					idxs.push(i);
					var tv:Float = 0.0;
					if (Reflect.hasField(nt, 'strumTime')) tv = nt.strumTime;
					times.push(tv);
				}
			}
			i++;
		}
		if (idxs.length < 1) return 0;

		// unspawnNotes 是 insert(0, …) 逆序堆的，必须按时间升序重排，顺序要和预演一致
		var order:Array<Int> = [for (k in 0...idxs.length) k];
		order.sort(function(a:Int, b:Int):Int
		{
			var at:Float = times[a];
			var bt:Float = times[b];
			if (at < bt) return -1;
			if (at > bt) return 1;
			return a - b;
		});

		beginRuntime();
		var n:Int = 0;
		var big:Int = 0;
		for (k in order)
		{
			var nt:Dynamic = cast list[idxs[k]];
			var t:Float = times[k];
			var mustPress:Bool = Reflect.hasField(nt, 'mustPress') ? (nt.mustPress == true) : true;
			var isTrap:Bool = false;
			if (ClientPrefs.data.skipTrapNotes && mustPress)
			{
				var tname:String = Reflect.hasField(nt, 'noteType') ? Std.string(nt.noteType) : '';
				if (ChartCache.isTrapName(tname)) isTrap = true;
			}
			var m:Int = nextMul(mustPress, t, isTrap);
			nt.noteMul = m;
			n++;
			if (m > 1) big++;
		}
		diag += 'APPLY notes=' + n + ' scaled=' + big + '\n';
		writeLog();
		return n;
	}

	/** 练习跳转 / 清掉前面音符后，把运行时游标快进到表下标 tableIndex（保持每颗倍率不错位） */
	public static function resyncRuntime(tableIndex:Int):Void
	{
		if (!ready) return;
		beginRuntime();
		if (!ChartCache.hasTable()) return;
		var n:Int = tableIndex;
		if (n > ChartCache.total) n = ChartCache.total;
		var i:Int = 0;
		while (i < n)
		{
			var p:Int = ChartCache.packs[i];
			var mustSide:Bool = (p & (1 << 13)) != 0;
			var isTrap:Bool = mustSide && ChartCache.isPlayerTrapPack(p);
			var s:Side = mustSide ? rtP : rtO;
			if (s != null)
			{
				s.feed(ChartCache.times[i]);
				if (!isTrap) s.take();
			}
			i++;
		}
	}

	// ===== v310：超性批量结算的按段求和 =====

	/** 某一侧前 n 颗（侧内序号，不含陷阱）累计的「假物量」 */
	public static function prefixMul(isPlayer:Bool, n:Int):Int
	{
		if (!ready) return n;
		if (n <= 0) return 0;
		var segs:Array<Dynamic> = isPlayer ? segP : segO;
		if (segs == null || segs.length < 1) return n;

		var lo:Int = 0;
		var hi:Int = segs.length - 1;
		var best:Int = -1;
		while (lo <= hi)
		{
			var mid:Int = (lo + hi) >> 1;
			var ms:Int = Std.int(segs[mid].start);
			if (ms <= n)
			{
				best = mid;
				lo = mid + 1;
			}
			else hi = mid - 1;
		}
		if (best < 0) return n;

		var g:Dynamic = segs[best];
		var seq:String = Std.string(g.seq);
		var len:Int = seq.length;
		if (len < 1) return n;

		var off:Int = n - Std.int(g.start);
		var cost:Int = Std.int(g.cost);
		var r:Int = g.sumBefore + Std.int(off / len) * cost;
		var rem:Int = off % len;
		var k:Int = 0;
		while (k < rem)
		{
			r += mulOf(seq.charCodeAt(k) - 48);
			k++;
		}
		return r;
	}

	/** [from, to) 这段（侧内序号）的假物量合计 */
	public static function sumMul(isPlayer:Bool, from:Int, to:Int):Int
	{
		if (to <= from) return 0;
		if (!ready) return to - from;
		return prefixMul(isPlayer, to) - prefixMul(isPlayer, from);
	}

	/** 给日志/调试用的一行摘要 */
	public static function describe():String
	{
		if (!ready) return 'no multiplier';
		return source + '(' + mode + '): all ' + entriesAll.length + ' / P ' + entriesPlayer.length
			+ ' / O ' + entriesOpp.length + ' entries, total ' + fakeTotal
			+ ' (P ' + fakePlayer + ' / O ' + fakeOpp + ') segs ' + segP.length + '/' + segO.length;
	}
}

/** 一侧（我方或对方）的倍率游标：吃事件、取一位、循环；同时记录「分段」供按段求和 */
private class Side
{
	public var own:Array<Dynamic>;
	public var shared:Array<Dynamic>;
	public var eiOwn:Int = 0;
	public var eiAll:Int = 0;
	public var ownSeq:String = '';
	public var allSeq:String = '';
	public var useOwn:Bool = false;
	public var idx:Int = 0;
	public var local:Int = 0;
	public var sum:Int = 0;
	public var segs:Array<Dynamic> = [];

	public function new(ownList:Array<Dynamic>, sharedList:Array<Dynamic>)
	{
		own = ownList;
		shared = sharedList;
	}

	inline function effSeq():String
	{
		return useOwn ? ownSeq : allSeq;
	}

	public function feed(t:Float):Void
	{
		var fired:Bool = false;
		var no:Int = (own == null) ? 0 : own.length;
		while (eiOwn < no)
		{
			var et:Float = own[eiOwn].t;
			if (et > t) break;
			ownSeq = Std.string(own[eiOwn].seq);
			useOwn = true;
			eiOwn++;
			fired = true;
		}
		var ns:Int = (shared == null) ? 0 : shared.length;
		while (eiAll < ns)
		{
			var at:Float = shared[eiAll].t;
			if (at > t) break;
			allSeq = Std.string(shared[eiAll].seq);
			eiAll++;
			fired = true;
		}
		if (!fired) return;
		idx = 0;
		var s:String = effSeq();
		if (s != null && s.length > 0)
			segs.push({start: local, sumBefore: sum, seq: s, cost: NoteMultiplier.cycleCost(s)});
	}

	public inline function take():Int
	{
		var s:String = effSeq();
		if (s == null || s.length < 1)
		{
			local++;
			return 1;
		}
		var d:Int = s.charCodeAt(idx) - 48;
		var m:Int = (d <= 0) ? 1 : (d > 9 ? 9 : d);
		idx++;
		if (idx >= s.length) idx = 0;
		local++;
		sum += m;
		return m;
	}
}

/** 预演用：两侧游标 + advance(统一入口) */
private class Sweeper
{
	public var sidePlayer:Side;
	public var sideOpp:Side;

	public function new()
	{
		sidePlayer = new Side(NoteMultiplier.entriesPlayer, NoteMultiplier.entriesAll);
		sideOpp = new Side(NoteMultiplier.entriesOpp, NoteMultiplier.entriesAll);
	}

	public inline function advance(t:Float, isPlayer:Bool, isTrap:Bool):Int
	{
		var s:Side = isPlayer ? sidePlayer : sideOpp;
		s.feed(t);
		if (isTrap) return 1;   // 陷阱不消耗倍率位，也不算物量
		return s.take();
	}
}
