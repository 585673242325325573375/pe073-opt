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
 * 扫描算法：times（音符时间，毫秒，已升序）× entries（倍率事件时间，毫秒，已升序）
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

	/** {t:Float(毫秒), seq:String}，按 t 升序 */
	public static var entries:Array<Dynamic> = [];

	public static var fakeTotal:Int = 0;
	public static var fakePlayer:Int = 0;
	public static var fakeOpp:Int = 0;

	/** 预演完成且确实有倍率事件（HUD 用它决定要不要走假物量口径） */
	public static var ready:Bool = false;

	/** 'json' = 读的 noteMultiplier.json；'events' = 回退 ChartCache.events；'' = 没有 */
	public static var source:String = '';

	/** 诊断信息：每次 load/preset 都会写进 noteMultiplier.log（游戏根目录），排查「没生效」用 */
	public static var diag:String = '';

	public static function reset():Void
	{
		entries = [];
		fakeTotal = 0;
		fakePlayer = 0;
		fakeOpp = 0;
		ready = false;
		source = '';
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
		entries = [];
		source = '';
		diag = 'NoteMultiplier v263.1\nsongFolder=' + songFolder + '\n';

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

		// 说明：这里**故意不做 events 回退** —— 要显式控制，有 noteMultiplier.json 才走假物量。
		// 想改成「直接用 .hcc 里自带的 Change Note Multiplier」，把下面两行打开即可：
		// if (entries.length < 1 && parseEvents()) source = 'events';

		if (entries.length < 1)
		{
			diag += 'RESULT: no multiplier entries\n';
			writeLog();
			return false;
		}

		entries.sort(function(a:Dynamic, b:Dynamic):Int
		{
			var at:Float = a.t;
			var bt:Float = b.t;
			return at < bt ? -1 : (at > bt ? 1 : 0);
		});
		return true;
	}

	/** 支持三种写法：
	 *   1) [[66782.6, "1010..."], ...]                     —— 最简（推荐手写）
	 *   2) {"events": [[66782.6, [["Change Note Multiplier","1010...",""]]], ...]}
	 *   3) {"song": {"events": [ ...同 2... ]}}            —— 直接拿谱面事件文件改名也行
	 */
	static function parseJson(raw:String):Bool
	{
		var d:Dynamic = null;
		try d = Json.parse(raw) catch (e:Dynamic) { return false; }
		if (d == null) return false;

		var arr:Dynamic = d;
		if (Reflect.hasField(arr, 'song') && Reflect.field(arr, 'song') != null)
			arr = Reflect.field(arr, 'song');
		if (Reflect.hasField(arr, 'events') && Reflect.field(arr, 'events') != null)
			arr = Reflect.field(arr, 'events');

		if (!Std.isOfType(arr, Array)) return false;

		for (item in cast(arr, Array<Dynamic>))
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
			entries.push({t: t, seq: seq});
		}
		return entries.length > 0;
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
				entries.push({t: t, seq: seq});
				break;
			}
		}
		return entries.length > 0;
	}

	/**
	 * 双指针预演：算出整首按倍率展开后的总物量，并按侧拆开。
	 * 必须在 ChartCache 建表完成（packs / times 非空）之后调用。
	 * v7 分块（packs == null）直接放弃 —— 没有整表就没法逐颗对位。
	 */
	public static function preset(oppChartPlay:Bool):Bool
	{
		fakeTotal = 0;
		fakePlayer = 0;
		fakeOpp = 0;
		ready = false;

		if (entries.length < 1)
		{
			diag += 'PRESET: no entries\n';
			writeLog();
			return false;
		}

		var packs:Vector<Int> = ChartCache.packs;
		var times:Vector<Int> = ChartCache.times;
		if (packs == null || times == null)
		{
			diag += 'PRESET: packs/times null (chunked=' + ChartCache.isChunked() + ')\n';
			writeLog();
			return false;
		}

		var n:Int = ChartCache.total;
		if (n < 1) return false;

		var en:Int = entries.length;
		var ei:Int = 0;

		var seq:String = '';
		var seqLen:Int = 0;
		var idx:Int = 0;

		var i:Int = 0;
		while (i < n)
		{
			var tt:Int = times[i];
			// 该音符之前（含同一毫秒）的所有倍率事件先吃掉
			while (ei < en)
			{
				var et:Float = entries[ei].t;
				if (et > tt) break;
				seq = entries[ei].seq;
				seqLen = seq.length;
				idx = 0;
				ei++;
			}

			var m:Int = 1;
			if (seqLen > 0)
			{
				var c:Null<Int> = seq.charCodeAt(idx);
				m = mulOf((c == null) ? 1 : (c - 48));
				idx++;
				if (idx >= seqLen) idx = 0;
			}

			var p:Int = packs[i];
			var mustSide:Bool = (p & (1 << 13)) != 0;

			fakeTotal += m;
			if (mustSide != oppChartPlay) fakePlayer += m;
			else fakeOpp += m;

			i++;
		}

		ready = true;
		diag += 'PRESET total=' + fakeTotal + ' player=' + fakePlayer + ' opp=' + fakeOpp
			+ ' entries=' + entries.length + '\n';
		writeLog();
		return true;
	}

	/** 给日志/调试用的一行摘要 */
	public static function describe():String
	{
		if (!ready) return 'no multiplier';
		return source + ': events ' + entries.length + ', total ' + fakeTotal
			+ ' (P ' + fakePlayer + ' / O ' + fakeOpp + ')';
	}
}