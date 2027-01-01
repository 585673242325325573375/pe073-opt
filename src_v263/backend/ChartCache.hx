package backend;

import haxe.ds.Vector;
import haxe.io.Bytes;
import sys.io.FileSeek;
import haxe.io.BytesInput;
import haxe.io.BytesOutput;
import sys.io.File;
import haxe.Json;
import sys.FileSystem;

/**
 * 谱面二进制缓存（HCC1 v2）
 * - 把千万级 note 的谱面 JSON 转成定长整型表（约 12B/note），配合 PlayState 的时间窗口懒实例化
 * - 支持多份“档案”（label），可重命名 / 切换 / 删除
 * - 记录每个 note 所属分节，长条长度用该分节的 stepCrochet，BPM 变化谱不会变形
 *
 * 目录：mods/cache/<folder>__<song>/<label>.hcc
 */
class ChartCache
{
	public static var active:Bool = false;

	public static var times:Vector<Int>;   // strumTime（毫秒）
	public static var susLens:Vector<Int>; // 长条长度（毫秒）
	public static var packs:Vector<Int>;  // data(3) | type(10)<<3 | mustPress<<13 | gfNote<<14 | section(10)<<15 | subMs(7)<<25

	public static var total:Int = 0;

	// ===== 前缀和（结算加速）=====
	// 每 CK_STEP 颗记录一次「我方音符(mustPress)的累计数量」。结算时用两次查表 + 少量残余替代逐颗循环。
	// 内存：2.5 亿颗 / 1024 × 4B ≈ 1MB。
	// ===== 诊断日志（v160）：写 chartcache_log.txt，GUI 构建下 trace 没有控制台可去 =====
	static var logBuf:StringBuf = null;
	static var ckBadIndex:Int = -1;

	public static function plog(s:String):Void
	{
		trace(s);
		if (logBuf == null) logBuf = new StringBuf();
		logBuf.add(s + '\n');
		#if sys
		try File.saveContent('chartcache_log.txt', logBuf.toString()) catch (e:Dynamic) {}
		#end
	}

	public static function logText():String
		return logBuf == null ? '' : logBuf.toString();

	static inline var CK_STEP:Int = 1024;
	static var ckPlayer:Vector<Int> = null;
	// v308：我方「陷阱箭头」（按 noteType 名识别）的检查点前缀和，位置与 ckPlayer 一一对应
	static var ckTrap:Vector<Int> = null;
	public static var trapNames:Array<String> = [];
	public static var trapMask:Array<Bool> = [];
	static var trapLoaded:Bool = false;
	static var ckSorted:Bool = true;
	static var ckReady:Bool = false;
	static var ckMode:String = 'none';
	public static var cursor:Int = 0;
	public static var types:Array<String> = [];

	public static var sectionCount:Int = 0;
	public static var sections:Array<Dynamic> = null;   // {startTime,lengthInSteps,bpm,flags...}
	public static var sectionSteps:Array<Float> = [];   // 每个分节的 stepCrochet（毫秒）

	public static var metaSong:String = '';
	public static var metaBpm:Float = 0;
	public static var metaSpeed:Float = 1;
	public static var metaPlayer1:String = 'bf';
	public static var metaPlayer2:String = 'dad';
	public static var metaGF:String = 'gf';
	public static var metaStage:String = '';
	public static var metaVoices:Bool = true;
	public static var metaRGB:Bool = false;
	public static var metaArrow:String = '';
	public static var metaSplash:String = '';
	public static var metaGoChar:String = '';
	public static var metaGoSound:String = '';
	public static var metaGoLoop:String = '';
	public static var metaGoEnd:String = '';
	public static var events:Array<Dynamic> = [];

	public static var key:String = '';      // 当前 cacheKey（'folder/song'）
	public static var label:String = '';    // 当前档案名
	public static var stubJson:String = '';  // 上次从缓存载入时的 json 名（重开用）
	public static var stubFolder:String = ''; // 上次从缓存载入时的目录名
	/** v256：编辑器退出进游戏时，PlayState 必须按缓存重装一次（SONG 是编辑器里的完整内存谱） */
	public static var forceReloadFromCache:Bool = false;

	static inline var MAGIC:Int = 0x48434331; // 'HCC1'
	static inline var VERSION:Int = 5;
	static inline var VERSION_CHUNK:Int = 6;
	static inline var VERSION_PARTS:Int = 7;      // 分卷：Haxe 的 seek() 是 32 位，单文件超 2GB 定不了位
	static inline var PART_MAX:Int = 1800000000;  // 单卷上限 1.8GB
	static inline var EDIT_MAX:Int = 3000000;      // v257：编辑器从表重建全谱的上限（3M 颗 ≈ 450MB 树）
	static inline var CACHE_DIR:String = 'mods/cache';

	static var oldNoteTypeList:Array<String> = ['', 'Alt Animation', 'Hey!', 'Hurt Note', 'GF Sing', 'No Animation'];

	// ---------------------------------------------------------------- 路径 / 档案管理

	public static function safeName(s:String):String
	{
		var out = new StringBuf();
		for (i in 0...s.length)
		{
			var c = s.charAt(i);
			if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.')
				out.add(c);
			else
				out.add('_');
		}
		return out.toString();
	}

	public static function songDir(key:String):String
	{
		return CACHE_DIR + '/' + safeName(key.split('/').join('__'));
	}

	public static function pathFor(key:String, lab:String):String
	{
		var l:String = (lab == null || lab.length < 1) ? 'auto' : safeName(lab);
		return songDir(key) + '/' + l + '.hcc';
	}

	/** 该谱面已有的档案名列表（按文件名排序） */
	public static function labelsFor(key:String):Array<String>
	{
		var out:Array<String> = [];
		#if MODS_ALLOWED
		var d:String = songDir(key);
		try
		{
			if (FileSystem.exists(d) && FileSystem.isDirectory(d))
			{
				for (f in FileSystem.readDirectory(d))
					if (f.length > 4 && f.substr(f.length - 4) == '.hcc')
						out.push(f.substr(0, f.length - 4));
			}
		}
		catch (e:Dynamic) {}
		#end
		return out;
	}

	/** 全部谱面的档案名并集（设置页下拉用） */
	public static function allLabels():Array<String>
	{
		var out:Array<String> = [];
		#if MODS_ALLOWED
		try
		{
			if (FileSystem.exists(CACHE_DIR))
			{
				for (d in FileSystem.readDirectory(CACHE_DIR))
				{
					var p = CACHE_DIR + '/' + d;
					if (!FileSystem.isDirectory(p)) continue;
					for (f in FileSystem.readDirectory(p))
						if (f.length > 4 && f.substr(f.length - 4) == '.hcc')
						{
							var l = f.substr(0, f.length - 4);
							if (out.indexOf(l) < 0) out.push(l);
						}
				}
			}
		}
		catch (e:Dynamic) {}
		#end
		return out;
	}

	/** 决定这次要读哪一份档案：设置里的优先，其次 auto，其次随便一份 */
	public static function resolveLabel(k:String):String
	{
		// v319：多 K 模式强制 json —— 缓存标签直接判空，整条 HCC 通道不会被选中
		if (MultiK.on()) return '';
		var want:String = ClientPrefs.data.cacheLabel;
		var labs:Array<String> = labelsFor(k);
		if (want != null && want.length > 0 && labs.indexOf(want) >= 0) return want;
		if (labs.indexOf('auto') >= 0) return 'auto';
		return labs.length > 0 ? labs[0] : '';
	}

	public static function exists(key:String, ?lab:String):Bool
	{
		#if MODS_ALLOWED
		if (lab != null) return FileSystem.exists(pathFor(key, lab));
		return resolveLabel(key).length > 0;
		#else
		return false;
		#end
	}

	public static function snapshot(key:String, newLabel:String):Bool
	{
		#if MODS_ALLOWED
		try
		{
			var src:String = pathFor(key, label);
			if (!FileSystem.exists(src)) return false;
			var dst:String = pathFor(key, newLabel);
			var dd:String = songDir(key);
			if (!FileSystem.exists(dd)) FileSystem.createDirectory(dd);
			File.saveBytes(dst, File.getBytes(src));
			trace('[ChartCache] snapshot ' + newLabel);
			return true;
		}
		catch (e:Dynamic) { trace('[ChartCache] snapshot failed: ' + e); return false; }
		#else
		return false;
		#end
	}

	public static function rename(key:String, oldLabel:String, newLabel:String):Bool
	{
		#if MODS_ALLOWED
		try
		{
			var src:String = pathFor(key, oldLabel);
			var dst:String = pathFor(key, newLabel);
			if (!FileSystem.exists(src) || FileSystem.exists(dst)) return false;
			File.saveBytes(dst, File.getBytes(src));
			FileSystem.deleteFile(src);
			return true;
		}
		catch (e:Dynamic) { trace('[ChartCache] rename failed: ' + e); return false; }
		#else
		return false;
		#end
	}

	public static function remove(key:String, lab:String):Bool
	{
		#if MODS_ALLOWED
		try
		{
			var p:String = pathFor(key, lab);
			if (FileSystem.exists(p)) FileSystem.deleteFile(p);
			return true;
		}
		catch (e:Dynamic) { trace('[ChartCache] delete failed: ' + e); return false; }
		#else
		return false;
		#end
	}

	// ---------------------------------------------------------------- 写

	public static function saveFrom(k:String, songJson:Dynamic, ?lab:String):Void
	{
		// v319：多 K 不写缓存（pack 只压 2bit lane，9K 存进去就是废表）
		if (MultiK.on()) return;
		#if MODS_ALLOWED
		try
		{
			var path:String = pathFor(k, lab == null ? 'auto' : lab);
			var dir:String = songDir(k);
			if (!FileSystem.exists(dir)) FileSystem.createDirectory(dir);

			var secs:Array<Dynamic> = songJson.notes;
			var noteTotal:Int = 0;
			var typeTable:Array<String> = [];
			var typeIndex:Map<String, Int> = new Map<String, Int>();

			for (sec in secs)
			{
				var sn:Array<Dynamic> = sec.sectionNotes;
				if (sn == null) continue;
				noteTotal += sn.length;
				for (n in sn)
				{
					var raw:Dynamic = n[3];
					var t:String = Std.isOfType(raw, String) ? raw : oldNoteTypeList[Std.int(raw)];
					if (t == null) t = '';
					if (!typeIndex.exists(t))
					{
						typeIndex.set(t, typeTable.length);
						typeTable.push(t);
					}
				}
			}

			var out = new BytesOutput();
			out.writeInt32(MAGIC);
			out.writeInt32(ClientPrefs.data.chunkCache ? VERSION_PARTS : VERSION);

			writeStr(out, songJson.song == null ? '' : songJson.song);
			out.writeFloat(songJson.bpm == null ? 0 : songJson.bpm);
			out.writeFloat(songJson.speed == null ? 1 : songJson.speed);
			writeStr(out, songJson.player1 == null ? 'bf' : songJson.player1);
			writeStr(out, songJson.player2 == null ? 'dad' : songJson.player2);
			writeStr(out, songJson.gfVersion == null ? 'gf' : songJson.gfVersion);
			writeStr(out, songJson.stage == null ? '' : songJson.stage);
			out.writeByte(songJson.needsVoices == null ? 1 : (songJson.needsVoices ? 1 : 0));
			out.writeByte(songJson.disableNoteRGB == null ? 0 : (songJson.disableNoteRGB ? 1 : 0));

			writeStr(out, songJson.arrowSkin == null ? '' : Std.string(songJson.arrowSkin));
			writeStr(out, songJson.splashSkin == null ? '' : Std.string(songJson.splashSkin));
			writeStr(out, songJson.gameOverChar == null ? '' : Std.string(songJson.gameOverChar));
			writeStr(out, songJson.gameOverSound == null ? '' : Std.string(songJson.gameOverSound));
			writeStr(out, songJson.gameOverLoop == null ? '' : Std.string(songJson.gameOverLoop));
			writeStr(out, songJson.gameOverEnd == null ? '' : Std.string(songJson.gameOverEnd));
			writeStr(out, songJson.events == null ? '[]' : Json.stringify(songJson.events));

			out.writeInt32(typeTable.length);
			for (t in typeTable) writeStr(out, t);

			out.writeInt32(secs.length);
			// v257：startTime 为空（编辑器保存出来的谱面通常没有这个字段）时按节长累加补出来，
			// 否则表里的时间轴全 0，编辑器就无法按时间把颗还原到正确的节（>1024 节时 pack 的
			// secIdx 只有 10bit，全部会被压在 1023）。
			var accSecT:Float = 0;
			var songBpmV:Float = (songJson.bpm == null) ? 0 : songJson.bpm;
			for (sec in secs)
			{
				var secLis:Int = (sec.lengthInSteps == null) ? 16 : Std.int(sec.lengthInSteps);
				var secBpm:Float = (sec.bpm == null) ? 0 : sec.bpm;
				var secSt:Float = (sec.startTime == null) ? 0 : sec.startTime;
				if (secSt <= 0 && accSecT > 0) secSt = accSecT;
				out.writeFloat(secSt);
				out.writeInt32(secLis);
				out.writeFloat(secBpm);
				var useBpmS:Float = (secBpm > 0) ? secBpm : songBpmV;
				accSecT = secSt + ((useBpmS > 0) ? secLis * (((60 / useBpmS) * 1000) / 4) : 0);
				var flags:Int = 0;
				if (sec.mustHitSection == true) flags |= 1;
				if (sec.changeBPM == true) flags |= 2;
				if (sec.altAnim == true) flags |= 4;
				if (sec.gfSection == true) flags |= 8;
				if (sec.typeOfSection != null) flags |= (Std.int(sec.typeOfSection) & 15) << 4;
				out.writeInt32(flags);
			}

			// ---- 组装定长表（12B/颗）：time / susLen / pack ----
			var timeArr:Vector<Int> = new Vector<Int>(noteTotal);
			var susArr:Vector<Int> = new Vector<Int>(noteTotal);
			var packArr:Vector<Int> = new Vector<Int>(noteTotal);
			var idx:Int = 0;
			var secIdx:Int = 0;
			var swapSecs:Int = 0;
			var swapNotes:Int = 0;
			var laneP:Array<Int> = [0, 0, 0, 0];
			var laneO:Array<Int> = [0, 0, 0, 0];
			var subNotes:Int = 0;
			var rep:StringBuf = new StringBuf();

			for (sec in secs)
			{
				var sn:Array<Dynamic> = sec.sectionNotes;
				if (sn == null) { secIdx++; continue; }
				var mustHit:Bool = sec.mustHitSection == true;
				var gfSec:Bool = sec.gfSection == true;
				var sBit:Int = ((secIdx > 1023 ? 1023 : secIdx) & 1023) << 15;

				var swapFields:Bool = false;
				if (sn.length >= 8)
				{
					var allZero1:Bool = true;
					var mask2:Int = 0;
					for (n in sn)
					{
						var v1:Int = Std.int(n[1]);
						if (v1 != 0) allZero1 = false;
						var v2:Int = Std.int(n[2] == null ? 0 : n[2]);
						if (v2 >= 0 && v2 <= 7) mask2 |= 1 << (v2 & 3);
					}
					var bits2:Int = 0;
					if ((mask2 & 1) != 0) bits2++;
					if ((mask2 & 2) != 0) bits2++;
					if ((mask2 & 4) != 0) bits2++;
					if ((mask2 & 8) != 0) bits2++;
					swapFields = allZero1 && bits2 >= 3;
				}
				if (swapFields) swapSecs++;

				for (n in sn)
				{
					var d:Int = Std.int(swapFields ? n[2] : n[1]);
					var noteData:Int = d % 4;
					if (noteData < 0) noteData += 4;
					var mustPress:Bool = mustHit;
					if (d > 3) mustPress = !mustHit;
					var gfNote:Bool = gfSec && d < 4;

					var raw:Dynamic = n[3];
					var t:String = Std.isOfType(raw, String) ? raw : oldNoteTypeList[Std.int(raw)];
					if (t == null) t = '';
					var ti:Int = typeIndex.exists(t) ? typeIndex.get(t) : 0;

					var susRaw:Dynamic = swapFields ? n[1] : n[2];
					var tF:Float = n[0];
					var tms:Int = Math.floor(tF);
					var subMs:Int = Math.round((tF - tms) * 128);
					if (subMs < 0) subMs = 0;
					if (subMs > 127) subMs = 127;
					if (subMs > 0) subNotes++;
					timeArr[idx] = tms;
					susArr[idx] = Std.int(susRaw == null ? 0 : susRaw);
					packArr[idx] = (noteData & 7) | ((ti & 1023) << 3) | (mustPress ? (1 << 13) : 0) | (gfNote ? (1 << 14) : 0) | sBit
						| (subMs << 25);
					if (swapFields) swapNotes++;
					if (mustPress) laneP[noteData]++; else laneO[noteData]++;
					idx++;
				}
				secIdx++;
			}

			// ---- 时间有序性 ----
			var disorder:Int = 0;
			var minT:Int = 0;
			var maxT:Int = 0;
			if (noteTotal > 0)
			{
				minT = timeArr[0];
				maxT = timeArr[0];
				var prevT:Int = timeArr[0];
				for (i in 1...noteTotal)
				{
					var tv:Int = timeArr[i];
					if (tv < prevT) disorder++;
					prevT = tv;
					if (tv < minT) minT = tv;
					if (tv > maxT) maxT = tv;
				}
			}
			var sortedMode:String = 'none';
			var order:Vector<Int> = null;
			if (disorder > 0)
			{
				var span:Int = maxT - minT + 1;
				if (span > 0 && span <= 6000000)
				{
					var cnt:Vector<Int> = new Vector<Int>(span);
					for (i in 0...noteTotal) cnt[timeArr[i] - minT]++;
					var sum:Int = 0;
					for (b in 0...span) { var c:Int = cnt[b]; cnt[b] = sum; sum += c; }
					var ord:Vector<Int> = new Vector<Int>(noteTotal);
					for (i in 0...noteTotal) { var bb:Int = timeArr[i] - minT; ord[cnt[bb]] = i; cnt[bb]++; }
					order = ord;
					sortedMode = 'counting';
				}
				else sortedMode = 'skipped span=' + span;
			}

			// ---- 落盘：分卷（v7，单卷 1.8GB 封顶）或整份（v5）----
			var wantChunk:Bool = ClientPrefs.data.chunkCache;
			if (wantChunk && noteTotal > 0)
			{
				writeParts(path, out.getBytes(), noteTotal, timeArr, susArr, packArr, order);
				sortedMode += ' chunked=' + Std.string(chosenBlock());
			}
			else
			{
				out.writeInt32(noteTotal);
				for (k in 0...noteTotal)
				{
					var src:Int = (order == null) ? k : order[k];
					out.writeInt32(timeArr[src]);
					out.writeInt32(susArr[src]);
					out.writeInt32(packArr[src]);
				}
				File.saveBytes(path, out.getBytes());
			}
			rep.add('total=' + noteTotal + ' disorder=' + disorder + ' sorted=' + sortedMode
				+ ' swapSections=' + swapSecs + ' swapNotes=' + swapNotes + ' subMilli=' + subNotes + '\n');
			rep.add('laneP=' + laneP.join(',') + ' laneO=' + laneO.join(',') + '\n');
			File.saveContent('diag_convert.txt', rep.toString());
						trace('[ChartCache] saved ' + path + ' (' + noteTotal + ' notes)');
		}
		catch (e:Dynamic)
			trace('[ChartCache] save failed: ' + e);
		#end
	}

	/** v257：按 startTime 时间轴二分出分节下标（用于把表里的颗还原到正确的节）。 */
	static function secIndexForTime(t:Float, nSec:Int):Int
	{
		if (sections == null || nSec <= 0) return 0;
		var lo:Int = 0;
		var hi:Int = nSec - 1;
		var res:Int = 0;
		while (lo <= hi)
		{
			var mid:Int = (lo + hi) >> 1;
			var st:Float = (sections[mid].startTime == null) ? 0 : sections[mid].startTime;
			if (st <= t) { res = mid; lo = mid + 1; }
			else hi = mid - 1;
		}
		return res;
	}

	/** v257：把当前内存表反向构造成一份 SwagSong（sectionNotes 全谱），供谱面编辑器直接编辑 hcc。
	 *  不读 json、不 Json.parse，编辑器数据源就是 .hcc 本身。
	 *  超过 EDIT_MAX 返回 null —— 树是 150B/颗，再大编辑器吃不住。 */
	public static function songObjectFromTable():Dynamic
	{
		if (!active || times == null || packs == null || susLens == null) return null;
		if (total <= 0) return null;
		if (total > EDIT_MAX)
		{
			trace('[ChartCache] edit table too big: ' + total + ' > ' + EDIT_MAX);
			return null;
		}
		var nSec:Int = sectionCount;
		if (nSec <= 0)
		{
			sections = [{ startTime: 0.0, lengthInSteps: 16, bpm: metaBpm, mustHitSection: true,
				changeBPM: false, altAnim: false, gfSection: false, typeOfSection: 0 }];
			sectionCount = 1;
			sectionSteps = [metaBpm > 0 ? ((60 / metaBpm) * 1000) / 4 : 0];
			nSec = 1;
		}
		var secs:Array<Dynamic> = [];
		for (i in 0...nSec)
		{
			var m:Dynamic = (sections != null && i < sections.length) ? sections[i] : null;
			secs.push({
				sectionNotes: [],
				lengthInSteps: (m == null || m.lengthInSteps == null) ? 16 : Std.int(m.lengthInSteps),
				bpm: (m == null || m.bpm == null) ? metaBpm : m.bpm,
				changeBPM: (m != null && m.changeBPM == true),
				mustHitSection: (m != null && m.mustHitSection == true),
				altAnim: (m != null && m.altAnim == true),
				gfSection: (m != null && m.gfSection == true),
				typeOfSection: (m == null || m.typeOfSection == null) ? 0 : Std.int(m.typeOfSection),
				startTime: (m == null || m.startTime == null) ? 0.0 : m.startTime
			});
		}
		// pack 里的 secIdx 只有 10bit（saveFrom 会把 >1023 的节压到 1023），
		// 所以节的归属优先按 startTime 时间轴反推；时间轴不可用时才退回 pack。
		var secTimeUsable:Bool = (nSec > 1);
		if (secTimeUsable && sections != null && sections.length >= nSec)
		{
			var s0:Float = (sections[0].startTime == null) ? 0 : sections[0].startTime;
			var s1:Float = (sections[nSec - 1].startTime == null) ? 0 : sections[nSec - 1].startTime;
			if (s0 == 0 && s1 == 0) secTimeUsable = false;
		}
		var typeCount:Int = (types == null) ? 0 : types.length;
		for (i in 0...total)
		{
			var p:Int = packs[i];
			var sec:Int = secTimeUsable ? secIndexForTime(times[i], nSec) : ((p >> 15) & 1023);
			if (sec < 0) sec = 0;
			if (sec >= nSec) sec = nSec - 1;
			var lane:Int = p & 7;
			if (lane > 3) lane = lane & 3;
			var ti:Int = (p >> 3) & 1023;
			var mustP:Bool = (p & (1 << 13)) != 0;
			var subMs:Int = (p >>> 25) & 127;
			var t:Float = times[i] + subMs / 128.0;
			var mustHit:Bool = (secs[sec].mustHitSection == true);
			// d 与 mustHitSection 的关系（saveFrom 里就是这么拆的）：相等 → lane，不等 → lane+4
			var d:Int = lane + ((mustP == mustHit) ? 0 : 4);
			var ty:String = (types != null && ti < typeCount) ? types[ti] : '';
			// 显式 Array<Dynamic>：sectionNotes 的每颗是 [strumTime:Float, data:Int, sus:Float, type:String]，
			// 直接写数组字面量会被推断成混合类型数组并报错
			var noteArr:Array<Dynamic> = [t, d, susLens[i], ty];
			secs[sec].sectionNotes.push(noteArr);
		}
		return {
			song: metaSong,
			notes: secs,
			events: (events == null ? [] : events),
			bpm: metaBpm,
			needsVoices: metaVoices,
			speed: metaSpeed,
			player1: metaPlayer1,
			player2: metaPlayer2,
			gfVersion: metaGF,
			stage: metaStage,
			disableNoteRGB: metaRGB,
			arrowSkin: (metaArrow != null && metaArrow.length > 0) ? metaArrow : null,
			splashSkin: (metaSplash != null && metaSplash.length > 0) ? metaSplash : null,
			gameOverChar: (metaGoChar != null && metaGoChar.length > 0) ? metaGoChar : null,
			gameOverSound: (metaGoSound != null && metaGoSound.length > 0) ? metaGoSound : null,
			gameOverLoop: (metaGoLoop != null && metaGoLoop.length > 0) ? metaGoLoop : null,
			gameOverEnd: (metaGoEnd != null && metaGoEnd.length > 0) ? metaGoEnd : null
		};
	}

	static function writeStr(out:BytesOutput, s:String):Void
	{
		out.writeInt32(s.length);
		for (i in 0...s.length) out.writeByte(s.charCodeAt(i) & 0xFF);
	}

	static function readStr(input:BytesInput):String
	{
		var len:Int = input.readInt32();
		var b = new StringBuf();
		for (i in 0...len) b.add(String.fromCharCode(input.readByte()));
		return b.toString();
	}

	// ---------------------------------------------------------------- 读

	public static function boot(k:String, lab:String):Dynamic
	{
		// v319：多 K 模式不读 HCC
		if (MultiK.on()) { active = false; return null; }
		#if MODS_ALLOWED
		try
		{
			var path:String = pathFor(k, lab);

			logBuf = new StringBuf();
			plog('=== ChartCache boot (v160) ===');
			plog('key=' + k + ' label=' + lab);
			plog('path=' + path);
			plog('settings: cacheCharts=' + ClientPrefs.data.cacheCharts
				+ ' chunkCache=' + ClientPrefs.data.chunkCache
				+ ' superPerf=' + ClientPrefs.data.superPerf
				+ ' noteLimit=' + ClientPrefs.data.noteLimit
				+ ' sortSpawn=' + ClientPrefs.data.sortSpawnNotes);

			// 注意：这里绝不能 File.getBytes(path)。
			// 单文件超 2^31-1 时 Haxe 的 Int 长度会溢出，整份读必然失败 —— v153 就是死在这。
			var fin = File.read(path, true);

			if (fin.readInt32() != MAGIC) { fin.close(); throw 'bad magic'; }
			var ver:Int = fin.readInt32();
			if (ver != VERSION && ver != VERSION_CHUNK && ver != VERSION_PARTS)
			{
				fin.close();
				throw 'bad version ' + ver;
			}
			chunked = (ver == VERSION_CHUNK || ver == VERSION_PARTS);
			multiPart = (ver == VERSION_PARTS);
			v6Single = (ver == VERSION_CHUNK);

			key = k;
			label = lab;

			metaSong = fStr(fin);
			metaBpm = fin.readFloat();
			metaSpeed = fin.readFloat();
			metaPlayer1 = fStr(fin);
			metaPlayer2 = fStr(fin);
			metaGF = fStr(fin);
			metaStage = fStr(fin);
			metaVoices = fin.readByte() == 1;
			metaRGB = fin.readByte() == 1;

			metaArrow = fStr(fin);
			metaSplash = fStr(fin);
			metaGoChar = fStr(fin);
			metaGoSound = fStr(fin);
			metaGoLoop = fStr(fin);
			metaGoEnd = fStr(fin);
			var eventsStr:String = fStr(fin);
			try
			{
				var ev:Dynamic = (eventsStr == null || eventsStr.length < 1) ? null : Json.parse(eventsStr);
				events = (ev == null) ? [] : cast ev;
			}
			catch (e:Dynamic) { events = []; }

			var typeCount:Int = fin.readInt32();
			types = [];
			for (i in 0...typeCount) types.push(fStr(fin));

			sectionCount = fin.readInt32();
			sections = [];
			sectionSteps = [];
			for (i in 0...sectionCount)
			{
				var st:Float = fin.readFloat();
				var lis:Int = fin.readInt32();
				var bpm:Float = fin.readFloat();
				var flags:Int = fin.readInt32();
				sections.push({
					startTime: st,
					lengthInSteps: lis,
					bpm: bpm,
					mustHitSection: (flags & 1) != 0,
					changeBPM: (flags & 2) != 0,
					altAnim: (flags & 4) != 0,
					gfSection: (flags & 8) != 0,
					typeOfSection: (flags >> 4) & 15
				});
				var useBpm:Float = (bpm > 0) ? bpm : metaBpm;
				sectionSteps.push(useBpm > 0 ? ((60 / useBpm) * 1000) / 4 : 0);
			}

			winPath = path;
			winStem = path.substr(0, path.length - 4);

			if (chunked)
			{
				total = Std.int(fin.readDouble());
				blockSize = fin.readInt32();
				blockCount = fin.readInt32();
				blockBase = new Vector<Int>(blockCount);
				blockFirst = new Vector<Int>(blockCount);
				blockOff = new Vector<Float>(blockCount);
				blockCarryCount = new Vector<Int>(blockCount);

				if (multiPart)
				{
					partCount = fin.readInt32();
					blockPart = new Vector<Int>(blockCount);
					blockOffI = new Vector<Int>(blockCount);
					for (i in 0...blockCount)
					{
						blockFirst[i] = fin.readInt32();
						blockBase[i] = fin.readInt32();
						fin.readInt32(); // 块内颗数可由 blockBase 推
						blockCarryCount[i] = fin.readInt32();
						blockPart[i] = fin.readInt32();
						blockOffI[i] = fin.readInt32();
						blockOff[i] = blockOffI[i];
					}
				}
				else
				{
					for (i in 0...blockCount)
					{
						blockFirst[i] = fin.readInt32();
						blockBase[i] = fin.readInt32();
						fin.readInt32();
						blockCarryCount[i] = fin.readInt32();
						blockOff[i] = fin.readDouble();
					}
				}
				fin.close();

				times = null;
				susLens = null;
				packs = null;
				winBlock = -1;
				winPrevBlock = -1;
				winFirst = 0;
				winN = 0;
				preBlock = -1;
				preBytes = null;
				preBusy = false;
				if (blockCount > 0) loadBlock(0);
			}
			else
			{
				total = fin.readInt32();
				// 注意：这里绝对不能写 `total * 12` 交给 Int。
				// 25.0 亿颗 × 12 = 3.0GB，早超过 Int32 上限（2,147,483,647），
				// 乘完变负数 → fin.read(负数) 抛异常 → 回落到解析 json（表现就是「V5 进不去」）。
				// 按 50 万颗一段分段读，段内 6MB，永远不溢出，还省掉一次性 3GB 的 Bytes 缓冲。
				times = new Vector<Int>(total);
				susLens = new Vector<Int>(total);
				packs = new Vector<Int>(total);
				var segSize:Int = 500000;
				var idx:Int = 0;
				while (idx < total)
				{
					var cnt:Int = total - idx;
					if (cnt > segSize) cnt = segSize;
					var nb:Int = cnt * 12;
					var seg:Bytes = fin.read(nb);
					var inp = new BytesInput(seg, 0, nb);
					for (j in 0...cnt)
					{
						times[idx + j] = inp.readInt32();
						susLens[idx + j] = inp.readInt32();
						packs[idx + j] = inp.readInt32();
					}
					seg = null;
					inp = null;
					idx += cnt;
				}
				fin.close();
				buildCheckpoints();
			}

			cursor = 0;
			active = total > 0;
			// 先把状态写进日志，再跑诊断（诊断会把日志一起写进 diag_clusters.txt）
			plog('[ChartCache] loaded ' + total + ' notes from ' + path
				+ (multiPart ? (' (parts=' + partCount + ')') : ' (single file)')
				+ (chunked ? ' [mode=chunked' + (multiPart ? '/parts' : '') + ']' : ' [mode=table]'));
			plog('[ChartCache] prefix=' + ckMode + (ckMode == 'unsorted' ? (' at index=' + ckBadIndex) : '')
				+ ' ckReady=' + ckReady + ' ckSlots=' + (ckPlayer == null ? 0 : ckPlayer.length)
				+ ' settle=' + (hasCk() ? 'prefix' : 'linear'));
			if (ClientPrefs.data.diagClusters)
			{
				try { diagClusters(); } catch (e:Dynamic) { plog('[ChartCache] diag failed: ' + e); }
			}

			return buildSwag();
		}
		catch (e:Dynamic)
		{
			plog('[ChartCache] load FAILED: ' + e);
			// v202：读到一半失败时，文件头已经把 chunked / blockCount 写进去了，
			// 不清掉的话下一次进歌会误以为还在分块模式
			resetBlockState();
			times = null;
			susLens = null;
			packs = null;
			active = false;
			total = 0;
			return null;
		}
		#else
		return null;
		#end
	}

	// ---------------------------------------------------------------- 前缀和 / 二分

	/** 整表模式（V5/V6 单文件）才有 times/packs 常驻，分块模式走线性结算 */
	public static function hasTable():Bool
		return (times != null && packs != null && total > 0);

	/** 检查点是否可用（不可用时调用方必须退回逐颗线性扫描） */
	public static inline function isChunked():Bool
		return chunked;

	public static function hasCk():Bool
		return ckReady && ckPlayer != null && ckSorted;

	public static function ckModeName():String
		return ckMode;

	/** 一趟 O(n)：建检查点，同时校验 times 是否非降（不满足就放弃检查点，绝不给出错误分数） */
	public static function buildCheckpoints():Void
	{
		ckReady = false;
		ckPlayer = null;
		ckTrap = null;
		ckSorted = true;
		ckMode = 'none';
		ckBadIndex = -1;
		var t0:Float = haxe.Timer.stamp();
		if (times == null || packs == null || total <= 0)
		{
			ckMode = 'no-table';
			return;
		}
		// v308：先把陷阱类型清单读进来（读盘只做一次），再按当前 types 建类型掩码
		loadTrapNames();
		rebuildTrapMask();
		var slots:Int = Std.int(total / CK_STEP) + 2;
		var cp:Vector<Int> = new Vector<Int>(slots);
		var tp:Vector<Int> = new Vector<Int>(slots);
		var cnt:Int = 0;
		var tcnt:Int = 0;
		var last:Float = Math.NEGATIVE_INFINITY;
		var ci:Int = 0;
		cp[0] = 0;
		tp[0] = 0;
		for (i in 0...total)
		{
			var tv:Int = times[i];
			if (tv < last)
			{
				// 谱面没排好序：二分不可用。放弃检查点，退回线性（正确性优先）
				ckSorted = false;
				ckMode = 'unsorted';
				ckBadIndex = i;
				plog('[ChartCache] times NOT sorted at index ' + i + ' (t=' + tv + ' < prev=' + Std.int(last)
					+ '), prefix disabled -> linear settle');
				return;
			}
			last = tv;
			if ((packs[i] & (1 << 13)) != 0) cnt++;
			if (trapTypeBit(packs[i])) tcnt++;   // v308：不看开关，先把类型前缀建好，读的时候再门控
			if (((i + 1) % CK_STEP) == 0)
			{
				ci++;
				cp[ci] = cnt;
				tp[ci] = tcnt;
			}
		}
		while (ci + 1 < slots)
		{
			ci++;
			cp[ci] = cnt;
			tp[ci] = tcnt;
		}
		ckPlayer = cp;
		ckTrap = tp;
		ckReady = true;
		ckMode = 'prefix';
		plog('[ChartCache] prefix checkpoints ready: step=' + CK_STEP + ' slots=' + (ci + 1)
			+ ' for ' + total + ' notes, build=' + Std.int((haxe.Timer.stamp() - t0) * 1000) + 'ms');
	}

	static inline function ckAt(i:Int):Int
	{
		if (ckPlayer == null) return 0;
		var j:Int = Std.int(i / CK_STEP);
		if (j < 0) return 0;
		if (j >= ckPlayer.length) return ckPlayer[ckPlayer.length - 1];
		return ckPlayer[j];
	}

	/** 第一个 times[i] > t 的下标（O(log n)，2.5 亿 ≈ 28 步） */
	/** 临时读块用的两槽缓存（不动播放窗口） */
	static var pkA:Bytes = null;
	static var pkAB:Int = -1;
	static var pkB:Bytes = null;
	static var pkBB:Int = -1;

	static function peekBytes(b:Int):Bytes
	{
		if (b == pkAB) return pkA;
		if (b == pkBB) return pkB;
		var n:Int = blockNotes(b);
		var cc:Int = blockCarry(b);
		if (n <= 0) return null;
		try
		{
			var fin = File.read(multiPart ? partPathOf(b) : winPath, true);
			fin.seek(blockOffInt(b), SeekBegin);
			var bytes:Bytes = fin.read((n + cc) * 12);
			fin.close();
			pkB = pkA;
			pkBB = pkAB;
			pkA = bytes;
			pkAB = b;
			return bytes;
		}
		catch (e:Dynamic) return null;
	}

	inline static function be32(b:Bytes, pos:Int):Int
	{
		return (b.get(pos) << 24) | (b.get(pos + 1) << 16) | (b.get(pos + 2) << 8) | b.get(pos + 3);
	}

	/** 分块态二分（v169）：先在「块首时间」上二分定位块，再只在那一块里二分。
	 *  之前这里直接 return total，导致跳读在 v7 下拿到 span=0、built=0 —— 分块谱面根本不跳读。 */
	static function ubChunked(t:Float):Int
	{
		var bc:Int = blockCount;
		if (bc <= 0) return 0;
		if (t < blockBase[0]) return 0;
		var lo:Int = 0;
		var hi:Int = bc - 1;
		while (lo < hi)
		{
			var mid:Int = (lo + hi + 1) >> 1;
			if (blockBase[mid] <= t) lo = mid; else hi = mid - 1;
		}
		var b:Int = lo;
		var guard:Int = 0;
		while (b < bc && guard < 8)
		{
			guard++;
			var cc:Int = blockCarry(b);
			var n:Int = blockNotes(b);
			var base:Int = blockFirst[b];
			var bytes:Bytes = peekBytes(b);
			if (bytes == null) return base + n;
			var a:Int = 0;
			var z:Int = n;
			while (a < z)
			{
				var m:Int = (a + z) >> 1;
				if (be32(bytes, (cc + m) * 12) <= t) a = m + 1; else z = m;
			}
			if (a < n || b + 1 >= bc) return base + a;
			b++;
		}
		return total;
	}

	public static function upperBoundTime(t:Float):Int
	{
		// v202：分块状态不完整（读盘失败/已清空）时不要进分块二分
		if (chunked && blockCount <= 0) return 0;
		if (times == null && chunked) return ubChunked(t);
		if (times == null) return total;
		var lo:Int = 0;
		var hi:Int = total;
		while (lo < hi)
		{
			var mid:Int = (lo + hi) >> 1;
			if (times[mid] <= t) lo = mid + 1;
			else hi = mid;
		}
		return lo;
	}

	/** [from, to) 区间内「我方音符」的精确数量：检查点差值 + 两端残余（≤ 2×CK_STEP） */
	public static function countMust(from:Int, to:Int):Int
	{
		if (from < 0) from = 0;
		if (to > total) to = total;
		if (to <= from || packs == null) return 0;
		if (!ckReady) return countMustLinear(from, to);

		var p0:Int = Std.int((from + CK_STEP - 1) / CK_STEP) * CK_STEP; // 上取整到检查点
		var pc:Int = Std.int(to / CK_STEP) * CK_STEP;                    // 下取整到检查点
		if (p0 > to) p0 = to;
		if (pc > to) pc = to;
		if (pc <= p0)
		{
			// 两端落在同一个检查点区间内：直接线性（≤ 2×CK_STEP 次）
			return countMustLinear(from, to);
		}
		var r:Int = ckAt(pc) - ckAt(p0);
		r += countMustLinear(from, p0);
		r += countMustLinear(pc, to);
		return r;
	}

	// ===== v308：陷阱箭头（我方侧） =====

	/** 读引擎根目录 / 模组根目录下的 trapNotes.txt（一行一个 noteType 名，# 开头是注释）。
	 *  没有这个文件就用内置清单。只读一次，之后走内存。 */
	public static function loadTrapNames():Void
	{
		if (trapLoaded) return;
		trapLoaded = true;
		trapNames = ['Trap', 'Hurt Note', 'HurtNote', 'No Hit', 'NoHit'];

		var cands:Array<String> = [];
		#if MODS_ALLOWED
		var cm:String = Mods.currentModDirectory;
		if (cm != null && cm.length > 0) cands.push('mods/' + cm + '/trapNotes.txt');
		#end
		cands.push('trapNotes.txt');
		cands.push('mods/trapNotes.txt');

		var raw:String = null;
		#if sys
		for (c in cands)
		{
			try
			{
				if (sys.FileSystem.exists(c))
				{
					raw = sys.io.File.getContent(c);
					break;
				}
			}
			catch (e:Dynamic) {}
		}
		#end
		if (raw == null) return;

		var extra:Array<String> = [];
		for (line in raw.split('\n'))
		{
			var t:String = StringTools.trim(line);
			if (t.length < 1 || t.charAt(0) == '#') continue;
			if (!extra.contains(t)) extra.push(t);
		}
		if (extra.length > 0) trapNames = extra;
	}

	/** 按当前 types 建立「类型下标 → 是否陷阱」的掩码。types 变了（换歌）就重建。 */
	public static function rebuildTrapMask():Void
	{
		loadTrapNames();
		trapMask = [];
		if (types == null) return;
		for (i in 0...types.length) trapMask.push(isTrapName(types[i]));
	}

	public static function isTrapName(name:String):Bool
	{
		if (name == null || name.length < 1) return false;
		loadTrapNames();
		return trapNames.contains(name);
	}

	/** 按 packs 里的类型下标判断是不是陷阱类型（不看 mustPress、不看开关） */
	static inline function trapTypeBit(p:Int):Bool
	{
		if (trapMask == null || trapMask.length < 1) return false;
		var ti:Int = (p >> 3) & 0x3FF;
		return (ti < trapMask.length) ? trapMask[ti] : false;
	}

	/** 这颗表项算不算「我方的陷阱箭头」：开关开着 + 我方侧(mustPress) + noteType 在清单里 */
	public static function isPlayerTrapPack(p:Int):Bool
	{
		if (!ClientPrefs.data.skipTrapNotes) return false;
		if ((p & (1 << 13)) == 0) return false;   // 对手侧照打，不排除
		return trapTypeBit(p);
	}

	static function ckTrapAt(i:Int):Int
	{
		if (ckTrap == null) return 0;
		var j:Int = Std.int(i / CK_STEP);
		if (j < 0) return 0;
		if (j >= ckTrap.length) return ckTrap[ckTrap.length - 1];
		return ckTrap[j];
	}

	/** [from, to) 区间内「我方陷阱箭头」的数量（与 countMust 同一套检查点，残余 ≤ 2×CK_STEP） */
	public static function countTrapMust(from:Int, to:Int):Int
	{
		if (!ClientPrefs.data.skipTrapNotes || trapMask.length < 1 || packs == null) return 0;
		if (from < 0) from = 0;
		if (to > total) to = total;
		if (to <= from) return 0;
		if (ckTrap == null || !ckReady) return countTrapMustLinear(from, to);

		var p0:Int = Std.int((from + CK_STEP - 1) / CK_STEP) * CK_STEP;
		var pc:Int = Std.int(to / CK_STEP) * CK_STEP;
		if (p0 > to) p0 = to;
		if (pc > to) pc = to;
		if (pc <= p0) return countTrapMustLinear(from, to);

		var r:Int = ckTrapAt(pc) - ckTrapAt(p0);
		r += countTrapMustLinear(from, p0);
		r += countTrapMustLinear(pc, to);
		return r;
	}

	static function countTrapMustLinear(from:Int, to:Int):Int
	{
		var r:Int = 0;
		var i:Int = from;
		while (i < to)
		{
			var p:Int = packs[i];
			if ((p & (1 << 13)) != 0 && trapTypeBit(p)) r++;
			i++;
		}
		return r;
	}

	/** v242：移植 Threadripper 的 NoteStore.passed(t, side) —— t 时刻「已过线」的音符头数量。
	 *  语义与 TE 一致：按谱面时间（time ≤ t）数音符头，长条只算 1 颗（susLen 不展开），
	 *  我方/对手分开（player=true 数 mustPress 一侧）。
	 *  有整表走「upperBoundTime + 检查点前缀」（O(log n) + ≤CK_STEP 残余）；
	 *  分块态/检查点未就绪没有常驻 packs，按总颗数比例插值（对应 TE 未加载块的线性插值）。 */
	public static function passed(t:Float, player:Bool):Float
	{
		var b:Int = upperBoundTime(t);
		if (b <= 0) return 0;
		if (packs == null || !hasCk())
		{
			if (total <= 0) return 0;
			return total * 0.5 * (b / total);
		}
		var must:Int = countMust(0, b);
		return player ? must : (b - must);
	}

	static function countMustLinear(from:Int, to:Int):Int
	{
		var r:Int = 0;
		for (i in from...to)
			if ((packs[i] & (1 << 13)) != 0) r++;
		return r;
	}

	/** 从文件流里读一个「长度 + 字节」字符串（和 writeStr 对称） */
	static function fStr(fin:sys.io.FileInput):String
	{
		var n:Int = fin.readInt32();
		if (n <= 0) return '';
		var b:Bytes = fin.read(n);
		var sb = new StringBuf();
		for (i in 0...n) sb.add(String.fromCharCode(b.get(i)));
		return sb.toString();
	}

	static function partPathOf(b:Int):String
	{
		var p:Int = (blockPart != null && b >= 0 && b < blockPart.length) ? blockPart[b] : 0;
		return winStem + '.hccp' + p;
	}

	static function blockOffInt(b:Int):Int
	{
		if (multiPart && blockOffI != null) return blockOffI[b];
		return Std.int(blockOff[b]);
	}

	// ---------------------------------------------------------------- 大谱面直接吃 JSON（不建 anon 树）
	// 为什么需要这条路径：Json.parse 会给每颗 note 建一个 anon object（150~200B/颗），
	// 5000 万颗就是 8GB 以上的树，加上文本本身，16G 机器必 OOM —— 这就是「没有 hcc 就打不开高物量」的真正原因。
	// 做法：不解析整棵树。按「分节对象」把 "notes" 数组切片，逐节 Json.parse（单节只有几百~几千颗），
	// 转成 12B/颗的定长表后立刻丢掉该节的树。峰值 = 原始文本 + 单节树，而不是全谱树。

	static var memTime:Vector<Int>;
	static var memSus:Vector<Int>;
	static var memPack:Vector<Int>;
	static var memCap:Int = 0;
	static var memN:Int = 0;
	static var memTypeIdx:Map<String, Int> = null;

	static function memGrow():Void
	{
		var nCap:Int = (memCap <= 0) ? 65536 : memCap * 2;
		var t:Vector<Int> = new Vector<Int>(nCap);
		var s:Vector<Int> = new Vector<Int>(nCap);
		var p:Vector<Int> = new Vector<Int>(nCap);
		if (memCap > 0)
		{
			for (i in 0...memN)
			{
				t[i] = memTime[i];
				s[i] = memSus[i];
				p[i] = memPack[i];
			}
		}
		memTime = t;
		memSus = s;
		memPack = p;
		memCap = nCap;
	}

	static function memPush(tv:Int, sv:Int, pv:Int):Void
	{
		if (memN >= memCap) memGrow();
		memTime[memN] = tv;
		memSus[memN] = sv;
		memPack[memN] = pv;
		memN++;
	}

	// 找到与 open 位置括号配对的闭合位置（跳过字符串内容与转义）
	static function matchPair(raw:String, open:Int):Int
	{
		var depth:Int = 0;
		var inStr:Bool = false;
		var esc:Bool = false;
		var i:Int = open;
		var len:Int = raw.length;
		while (i < len)
		{
			var c:Int = raw.charCodeAt(i);
			if (inStr)
			{
				if (esc) esc = false;
				else if (c == 92) esc = true;
				else if (c == 34) inStr = false;
			}
			else
			{
				if (c == 34) inStr = true;
				else if (c == 91 || c == 123) depth++;
				else if (c == 93 || c == 125)
				{
					depth--;
					if (depth == 0) return i;
				}
			}
			i++;
		}
		return len - 1;
	}

	static function numBefore(raw:String, ky:String, limit:Int, def:Float):Float
	{
		var idx:Int = raw.indexOf(ky);
		if (idx < 0 || idx > limit) return def;
		var c:Int = raw.indexOf(':', idx);
		if (c < 0 || c > limit) return def;
		var i:Int = c + 1;
		var len:Int = raw.length;
		while (i < len && (raw.charCodeAt(i) == 32 || raw.charCodeAt(i) == 9 || raw.charCodeAt(i) == 10 || raw.charCodeAt(i) == 13)) i++;
		var st:Int = i;
		while (i < len)
		{
			var ch:Int = raw.charCodeAt(i);
			if (ch == 44 || ch == 125 || ch == 93 || ch == 32 || ch == 10 || ch == 13 || ch == 9) break;
			i++;
		}
		if (i <= st) return def;
		var v:Float = Std.parseFloat(raw.substr(st, i - st));
		if (Math.isNaN(v)) return def;
		return v;
	}

	static function strBefore(raw:String, ky:String, limit:Int, def:String):String
	{
		var idx:Int = raw.indexOf(ky);
		if (idx < 0 || idx > limit) return def;
		return strAfter(raw, idx);
	}

	static function strAfter(raw:String, kyIdx:Int):String
	{
		var c:Int = raw.indexOf(':', kyIdx);
		if (c < 0) return '';
		var q:Int = raw.indexOf('"', c);
		if (q < 0) return '';
		var i:Int = q + 1;
		var b = new StringBuf();
		var len:Int = raw.length;
		while (i < len)
		{
			var ch:Int = raw.charCodeAt(i);
			if (ch == 92)
			{
				var nx:Int = (i + 1 < len) ? raw.charCodeAt(i + 1) : 0;
				if (nx == 110) b.add('\n');
				else if (nx == 116) b.add('\t');
				else if (nx == 114) b.add('\r');
				else b.add(String.fromCharCode(nx));
				i += 2;
				continue;
			}
			if (ch == 34) break;
			b.add(String.fromCharCode(ch));
			i++;
		}
		return b.toString();
	}

	static function boolBefore(raw:String, ky:String, limit:Int, def:Bool):Bool
	{
		var idx:Int = raw.indexOf(ky);
		if (idx < 0 || idx > limit) return def;
		var c:Int = raw.indexOf(':', idx);
		if (c < 0) return def;
		var t:Int = raw.indexOf('true', c);
		var f:Int = raw.indexOf('false', c);
		if (t >= 0 && (f < 0 || t < f)) return true;
		if (f >= 0) return false;
		return def;
	}

	static function memApplySection(sec:Dynamic, secIdx:Int):Void
	{
		var startTime:Float = (sec.startTime == null) ? 0 : sec.startTime;
		var lis:Int = (sec.lengthInSteps == null) ? 16 : Std.int(sec.lengthInSteps);
		var bpmV:Float = (sec.bpm == null) ? 0 : sec.bpm;
		var mustHit:Bool = (sec.mustHitSection == true);
		var gfSec:Bool = (sec.gfSection == true);
		var changeBpm:Bool = (sec.changeBPM == true);
		var altAn:Bool = (sec.altAnim == true);
		sections.push({
			startTime: startTime,
			lengthInSteps: lis,
			bpm: bpmV,
			mustHitSection: mustHit,
			changeBPM: changeBpm,
			altAnim: altAn,
			gfSection: gfSec,
			typeOfSection: (sec.typeOfSection == null) ? 0 : Std.int(sec.typeOfSection)
		});

		var sn:Array<Dynamic> = sec.sectionNotes;
		if (sn == null) return;
		var sBit:Int = ((secIdx > 1023 ? 1023 : secIdx) & 1023) << 15;

		// 字段顺序自检：与 saveFrom 完全一致，防止 [time, 长条, lane] 这种反序谱被压成「只有左箭头」
		var swapFields:Bool = false;
		if (sn.length >= 8)
		{
			var allZero1:Bool = true;
			var mask2:Int = 0;
			for (n in sn)
			{
				if (Std.int(n[1]) != 0) allZero1 = false;
				var v2:Int = Std.int(n[2] == null ? 0 : n[2]);
				if (v2 >= 0 && v2 <= 7) mask2 |= 1 << (v2 & 3);
			}
			var bits2:Int = 0;
			if ((mask2 & 1) != 0) bits2++;
			if ((mask2 & 2) != 0) bits2++;
			if ((mask2 & 4) != 0) bits2++;
			if ((mask2 & 8) != 0) bits2++;
			swapFields = allZero1 && bits2 >= 3;
		}

		for (n in sn)
		{
			var d:Int = Std.int(swapFields ? n[2] : n[1]);
			if (d < 0) continue; // 旧式事件行，不进 note 表
			var noteData:Int = d % 4;
			if (noteData < 0) noteData += 4;
			var mustPress:Bool = mustHit;
			if (d > 3) mustPress = !mustHit;
			var gfNote:Bool = gfSec && d < 4;

			var rawT:Dynamic = n[3];
			var tName:String = Std.isOfType(rawT, String) ? rawT : oldNoteTypeList[Std.int(rawT)];
			if (tName == null) tName = '';
			var ti:Int = 0;
			if (memTypeIdx.exists(tName)) ti = memTypeIdx.get(tName);
			else
			{
				ti = types.length;
				memTypeIdx.set(tName, ti);
				types.push(tName);
			}

			var susRaw:Dynamic = swapFields ? n[1] : n[2];
			var tF:Float = n[0];
			var tms:Int = Math.floor(tF);
			var subMs:Int = Math.round((tF - tms) * 128);
			if (subMs < 0) subMs = 0;
			if (subMs > 127) subMs = 127;

			memPush(tms, Std.int(susRaw == null ? 0 : susRaw),
				(noteData & 7) | ((ti & 1023) << 3) | (mustPress ? (1 << 13) : 0) | (gfNote ? (1 << 14) : 0) | sBit | (subMs << 25));
		}
	}

	/**
	 * 直接吃整段谱面 JSON 文本，产出与 hcc 完全同构的内存表，并返回 stub SwagSong。
	 * 失败返回 null（调用方回落到原版 Json.parse）。
	 */
	public static function loadFromJsonString(k:String, raw:String):Dynamic
	{
		// v319：多 K 走完整 Json 解析，不走定长表
		if (MultiK.on()) return null;
		try
		{
			var nk:Int = raw.indexOf('"notes"');
			if (nk < 0) return null;
			var arrStart:Int = raw.indexOf('[', nk);
			if (arrStart < 0) return null;

			key = k;
			label = 'stream';
			types = [];
			memTypeIdx = new Map<String, Int>();
			sections = [];
			sectionSteps = [];
			sectionCount = 0;
			memN = 0;
			memCap = 0;
			memTime = null;
			memSus = null;
			memPack = null;
			memGrow();

			// ---- meta：只扫 notes 之前，避免命中每节的 bpm ----
			metaBpm = numBefore(raw, '"bpm"', nk, 150);
			metaSpeed = numBefore(raw, '"speed"', nk, 1);
			var s1:Int = raw.indexOf('"song"');
			var s2:Int = (s1 >= 0) ? raw.indexOf('"song"', s1 + 6) : -1;
			metaSong = (s2 >= 0 && s2 < nk) ? strAfter(raw, s2) : '';
			metaPlayer1 = strBefore(raw, '"player1"', nk, 'bf');
			metaPlayer2 = strBefore(raw, '"player2"', nk, 'dad');
			metaGF = strBefore(raw, '"gfVersion"', nk, 'gf');
			metaStage = strBefore(raw, '"stage"', nk, '');
			metaVoices = boolBefore(raw, '"needsVoices"', nk, true);
			metaRGB = boolBefore(raw, '"disableNoteRGB"', nk, false);
			metaArrow = strBefore(raw, '"arrowSkin"', nk, '');
			metaSplash = strBefore(raw, '"splashSkin"', nk, '');
			metaGoChar = strBefore(raw, '"gameOverChar"', nk, '');
			metaGoSound = strBefore(raw, '"gameOverSound"', nk, '');
			metaGoLoop = strBefore(raw, '"gameOverLoop"', nk, '');
			metaGoEnd = strBefore(raw, '"gameOverEnd"', nk, '');

			// ---- events（一般很小，直接切片解析）----
			events = [];
			var ek:Int = raw.indexOf('"events"');
			if (ek >= 0)
			{
				var eb:Int = raw.indexOf('[', ek);
				if (eb >= 0)
				{
					var ee:Int = matchPair(raw, eb);
					try
					{
						var ev:Dynamic = Json.parse(raw.substr(eb, ee - eb + 1));
						if (ev != null) events = cast ev;
					}
					catch (e:Dynamic) {}
				}
			}

			// ---- 逐节切片 ----
			var i:Int = arrStart + 1;
			var secIdx:Int = 0;
			var len:Int = raw.length;
			while (i < len)
			{
				var c:Int = raw.charCodeAt(i);
				if (c == 32 || c == 9 || c == 10 || c == 13 || c == 44)
				{
					i++;
					continue;
				}
				if (c == 93) break; // ']'
				if (c != 123)
				{
					i++;
					continue;
				}
				var e:Int = matchPair(raw, i);
				var seg:String = raw.substr(i, e - i + 1);
				try
				{
					var sec:Dynamic = Json.parse(seg);
					if (sec != null) memApplySection(sec, secIdx);
				}
				catch (err:Dynamic)
				{
					trace('[ChartCache] section ' + secIdx + ' parse failed: ' + err);
				}
				secIdx++;
				i = e + 1;
			}

			sectionCount = sections.length;
			for (sec in sections)
			{
				var useBpm:Float = (sec.bpm > 0) ? sec.bpm : metaBpm;
				sectionSteps.push(useBpm > 0 ? ((60 / useBpm) * 1000) / 4 : 0);
			}

			total = memN;
			if (total <= 0)
			{
				active = false;
				return null;
			}

			// 时间有序性：表按分节顺序写，不保证全局升序（与 saveFrom 同口径）
			var disorder:Int = 0;
			var prevT:Int = memTime[0];
			var minT:Int = memTime[0];
			var maxT:Int = memTime[0];
			for (j in 1...total)
			{
				var tv:Int = memTime[j];
				if (tv < prevT) disorder++;
				prevT = tv;
				if (tv < minT) minT = tv;
				if (tv > maxT) maxT = tv;
			}

			if (disorder > 0)
			{
				var span:Int = maxT - minT + 1;
				if (span <= 0 || span > 6000000)
				{
					// 时间跨度过大，计数排序会额外吃一大块内存：放弃这条路径，交回原版解析
					active = false;
					total = 0;
					return null;
				}
				var cnt:Vector<Int> = new Vector<Int>(span);
				for (j in 0...total) cnt[memTime[j] - minT]++;
				var sum:Int = 0;
				for (b in 0...span)
				{
					var c2:Int = cnt[b];
					cnt[b] = sum;
					sum += c2;
				}
				var order:Vector<Int> = new Vector<Int>(total);
				for (j in 0...total)
				{
					var bb:Int = memTime[j] - minT;
					order[cnt[bb]] = j;
					cnt[bb]++;
				}
				var t2:Vector<Int> = new Vector<Int>(total);
				var s2v:Vector<Int> = new Vector<Int>(total);
				var p2:Vector<Int> = new Vector<Int>(total);
				for (j in 0...total)
				{
					var src:Int = order[j];
					t2[j] = memTime[src];
					s2v[j] = memSus[src];
					p2[j] = memPack[src];
				}
				memTime = t2;
				memSus = s2v;
				memPack = p2;
			}

			times = memTime;
			susLens = memSus;
			packs = memPack;
			memTime = null;
			memSus = null;
			memPack = null;
			memCap = 0;
			cursor = 0;
			active = true;

			trace('[ChartCache] streamed json: ' + total + ' notes, ' + sectionCount + ' sections, types=' + types.length);
			return buildSwag();
		}
		catch (e:Dynamic)
		{
			trace('[ChartCache] stream parse failed: ' + e);
			active = false;
			total = 0;
			return null;
		}
	}

	public static function stepFor(secIdx:Int):Float
	{
		if (sectionSteps != null && secIdx >= 0 && secIdx < sectionSteps.length && sectionSteps[secIdx] > 0)
			return sectionSteps[secIdx];
		return Conductor.stepCrochet;
	}

	static function buildSwag():Dynamic
	{
		var secArray:Array<Dynamic> = [];
		for (sec in sections)
		{
			secArray.push({
				sectionNotes: [],
				lengthInSteps: sec.lengthInSteps,
				typeOfSection: sec.typeOfSection,
				mustHitSection: sec.mustHitSection,
				bpm: sec.bpm,
				changeBPM: sec.changeBPM,
				altAnim: sec.altAnim,
				gfSection: sec.gfSection
			});
		}

		return {
			song: metaSong,
			notes: secArray,
			events: events == null ? [] : events,
			bpm: metaBpm,
			needsVoices: metaVoices,
			speed: metaSpeed,
			player1: metaPlayer1,
			player2: metaPlayer2,
			gfVersion: metaGF,
			stage: metaStage,
			disableNoteRGB: metaRGB,
			arrowSkin: metaArrow.length > 0 ? metaArrow : null,
			splashSkin: metaSplash.length > 0 ? metaSplash : null,
			gameOverChar: metaGoChar.length > 0 ? metaGoChar : null,
			gameOverSound: metaGoSound.length > 0 ? metaGoSound : null,
			gameOverLoop: metaGoLoop.length > 0 ? metaGoLoop : null,
			gameOverEnd: metaGoEnd.length > 0 ? metaGoEnd : null
		};
	}

	/**
	 * v202：把分块/窗口/检查点这些「跟上一首歌绑定」的静态状态全部归零。
	 * 以前 clear() 只清了表，chunked / blockCount / winBlock 这些还留着，
	 * 开过 hcc 之后再次进歌（重开、从设置返回、编辑器退出）会被误判成「分块缓存」，
	 * 拿着已经置空的分块表去读块 —— 表现就是谱面加载不出来。
	 */
	static function resetBlockState():Void
	{
		chunked = false;
		multiPart = false;
		v6Single = false;
		blockSize = 0;
		blockCount = 0;
		blockBase = null;
		blockFirst = null;
		blockOff = null;
		blockOffI = null;
		blockPart = null;
		partCount = 0;
		blockCarryCount = null;
		carryCount = 0;
		carryTimes = null;
		carrySus = null;
		carryPacks = null;
		winPath = '';
		winStem = '';
		winBlock = -1;
		winFirst = 0;
		winN = 0;
		winTimes = null;
		winSus = null;
		winPacks = null;
		winPrevBlock = -1;
		winPrevFirst = 0;
		winPrevN = 0;
		winPrevT = null;
		winPrevS = null;
		winPrevP = null;
		preBlock = -1;
		preBytes = null;
		preBusy = false;
		ckReady = false;
		ckPlayer = null;
		ckTrap = null;
		ckSorted = true;
		ckMode = 'none';
		ckBadIndex = -1;
	}

	public static function clear():Void
	{
		active = false;
		cursor = 0;
		total = 0;
		times = null;
		susLens = null;
		packs = null;
		sections = null;
		sectionSteps = [];
		types = [];
		sectionCount = 0;
		events = [];
		resetBlockState();
		// v196：上一首的元数据一起清掉 —— 否则关 hcc 换歌时舞台名/歌名会串味
		key = '';
		label = '';
		metaSong = '';
		metaStage = '';
		metaPlayer1 = 'bf';
		metaPlayer2 = 'dad';
		metaGF = 'gf';
	}

	/**
	 * 和弦完整性诊断：扫描「同一毫秒」的簇，看同一侧（玩家/对手）的 4 条 lane 有没有重复/缺格。
	 * 只在簇大小 2~8 颗时判定（更大的是密集段的正常堆叠，不是和弦）。
	 * 结果写到游戏根目录 diag_clusters.txt（很小，几十行）。
	 */
	public static function diagClusters():Void
	{
		if (chunked) { trace('[ChartCache] diag skipped (chunked)'); return; }
		if (total < 1) return;
		var sb:StringBuf = new StringBuf();
		var perLane:Array<Array<Int>> = [[0, 0, 0, 0], [0, 0, 0, 0]];
		var maxT:Int = 0;
		var i:Int = 0;
		while (i < total)
		{
			var tms:Int = times[i];
			var p:Int = packs[i];
			var lane:Int = (p & 7) & 3;
			var side:Int = ((p & (1 << 13)) != 0) ? 1 : 0;
			perLane[side][lane]++;
			if (tms > maxT) maxT = tms;
			i++;
		}

		var bucketMs:Int = 100;
		var nb:Int = Std.int(maxT / bucketMs) + 2;
		var buckets:Array<Array<Int>> = [];
		var b:Int = 0;
		while (b < nb)
		{
			buckets.push([0, 0, 0, 0, 0, 0, 0, 0]);
			b++;
		}
		i = 0;
		while (i < total)
		{
			var p:Int = packs[i];
			var lane:Int = (p & 7) & 3;
			var side:Int = ((p & (1 << 13)) != 0) ? 1 : 0;
			var bk:Int = Std.int(times[i] / bucketMs);
			if (bk >= 0 && bk < nb) buckets[bk][side * 4 + lane]++;
			i++;
		}

		sb.add('--- overall lane histogram ---\n');
		sb.add('player   lane0=' + perLane[1][0] + ' lane1=' + perLane[1][1] + ' lane2=' + perLane[1][2] + ' lane3=' + perLane[1][3] + '\n');
		sb.add('opponent lane0=' + perLane[0][0] + ' lane1=' + perLane[0][1] + ' lane2=' + perLane[0][2] + ' lane3=' + perLane[0][3] + '\n');

		sb.add('--- per 100ms buckets (P=player 0123, O=opponent 0123) ---\n');
		b = 0;
		var printed:Int = 0;
		while (b < nb)
		{
			var a:Array<Int> = buckets[b];
			var totP:Int = a[0] + a[1] + a[2] + a[3];
			var totO:Int = a[4] + a[5] + a[6] + a[7];
			if (totP + totO >= 20 && printed < 3000)
			{
				printed++;
				sb.add('t=' + (b * bucketMs) + ' P=' + a[0] + ',' + a[1] + ',' + a[2] + ',' + a[3]
					+ ' O=' + a[4] + ',' + a[5] + ',' + a[6] + ',' + a[7]
					+ ' Ptot=' + totP + ' Otot=' + totO + '\n');
			}
			b++;
		}

		var step:Int = Std.int(total / 40);
		if (step < 1) step = 1;
		sb.add('--- raw samples every ' + step + ' notes ---\n');
		var k:Int = 0;
		while (k < total)
		{
			var p:Int = packs[k];
			var laneTxt:String = ((p & (1 << 13)) != 0) ? 'P' : 'O';
			sb.add('#' + k + ' t=' + times[k] + ' lane=' + ((p & 7) & 3) + ' side=' + laneTxt
				+ ' type=' + ((p >> 3) & 1023) + ' sus=' + susLens[k] + '\n');
			k += step;
		}

		sb.add('--- summary ---\n');
		sb.add('totalNotes=' + total + ' maxT=' + maxT + '\n');
		sb.add('\n--- chartcache log ---\n');
		sb.add(logText());
		File.saveContent('diag_clusters.txt', sb.toString());
		trace('[ChartCache] diag written, notes=' + total);
	}


	// ================================================================ 分块（HCC1 v6）
	//
	// 为什么要分块：整份表是「一条连续大数组」（12B/颗），1 亿颗 = 1.2GB 单块，
	// 既贴 int32 单块上限，也把整张谱钉死在内存里。分块后只留「当前块 + 预读块」，
	// 峰值 = 块大小 × 2，与总物量无关。
	//
	// 文件布局：
	//   magic | ver=6 | 元信息 … | types | sections
	//   | totalNotes(Int64) | blockSize(Int32) | blockCount(Int32)
	//   | 块表 blockCount × (firstTime:Int32, base:Int32, count:Int32, offset:Double)
	//   | 块数据 每块 count × (time:Int32, susLen:Int32, pack:Int32)
	//
	// v5（整份）照旧能读：chunked=false，走老路径。

	public static var chunked:Bool = false;
	public static var blockSize:Int = 0;
	public static var blockCount:Int = 0;
	public static var blockBase:Vector<Int>;
	public static var blockFirst:Vector<Int>;
	public static var blockOff:Vector<Float>;
	public static var blockPart:Vector<Int>;   // v7：该块在哪个分卷
	static var blockOffI:Vector<Int>;          // v7：块在分卷内的 32 位偏移
	public static var partCount:Int = 0;
	public static var multiPart:Bool = false;
	static var v6Single:Bool = false;

	static var winPath:String = '';
	static var winStem:String = '';
	static var winBlock:Int = -1;
	static var winFirst:Int = 0;
	static var winN:Int = 0;
	static var winTimes:Vector<Int>;
	static var winSus:Vector<Int>;
	static var winPacks:Vector<Int>;

	// 跨块长条：写盘时把「上一块里还没结束的长条头」复制到本块的 carry 区，
	// 这样单独只有本块时也能还原一条跨越边界的 hold（中途开播 / 跳转时用）。
	public static var carryCount:Int = 0;
	public static var blockCarryCount:Vector<Int>;
	static var carryTimes:Vector<Int>;
	static var carrySus:Vector<Int>;
	static var carryPacks:Vector<Int>;

	// 双块窗口：当前块 + 上一块。结算指针偶尔回看上一块时不用再读盘，也不会来回抖。
	static var winPrevBlock:Int = -1;
	static var winPrevFirst:Int = 0;
	static var winPrevN:Int = 0;
	static var winPrevT:Vector<Int>;
	static var winPrevS:Vector<Int>;
	static var winPrevP:Vector<Int>;

	static var preBlock:Int = -1;
	static var preBytes:Bytes = null;
	static var preBusy:Bool = false;

	/** 当前配置的块大小：开 hcc 缓存 1000 万/块，关掉 5 万/块 */
	public static function chosenBlock():Int
	{
		// v169：分块缓存的块从 1000 万降到 25 万。
		// 1000 万/块 = 120MB，单次读盘 1~3 秒，表现就是「一秒 0 帧、然后突然回到满帧」。
		// 25 万/块 = 3MB，约 10ms，配合后台预读基本看不到卡顿。
		// 注意：只影响新建缓存；旧缓存按文件头里的块表读，块大小不会被改。
		return ClientPrefs.data.cacheCharts ? 250000 : 50000;
	}

	public static function blockCarry(b:Int):Int
	{
		if (blockCarryCount == null || b < 0 || b >= blockCount) return 0;
		return blockCarryCount[b];
	}

	/** 当前块内颗数 */
	public static function blockNotes(b:Int):Int
	{
		if (b < 0 || b >= blockCount) return 0;
		var next:Int = (b + 1 < blockCount) ? blockBase[b + 1] : total;
		return next - blockBase[b];
	}

	public static function blockOf(i:Int):Int
	{
		if (blockCount <= 0) return 0;
		var lo:Int = 0;
		var hi:Int = blockCount - 1;
		var res:Int = 0;
		while (lo <= hi)
		{
			var mid:Int = (lo + hi) >> 1;
			if (blockBase[mid] <= i) { res = mid; lo = mid + 1; }
			else hi = mid - 1;
		}
		return res;
	}

	public static function loadBlock(b:Int):Void
	{
		if (b < 0 || b >= blockCount || b == winBlock || winStem.length < 1) return;
		var base:Int = blockBase[b];
		var n:Int = blockNotes(b);
		if (n <= 0) return;
		var cc:Int = blockCarry(b);

		var bytes:Bytes = null;
		var tRead:Float = haxe.Timer.stamp();
		// 先看后台预读队列里有没有这一块（v169：预读改成「多块 + 互斥队列」，不再只有一个槽）
		preLock.acquire();
		if (preStore.exists(b))
		{
			bytes = preStore.get(b);
			preStore.remove(b);
		}
		preLock.release();
		if (bytes == null && preBlock == b && preBytes != null)
		{
			bytes = preBytes;
			preBytes = null;
			preBlock = -1;
		}
		if (bytes == null)
		{
			try
			{
				var fin = File.read(multiPart ? partPathOf(b) : winPath, true);
				fin.seek(blockOffInt(b), SeekBegin);
				bytes = fin.read((n + cc) * 12);
				fin.close();
			}
			catch (e:Dynamic)
			{
				trace('[ChartCache] block ' + b + ' read failed: ' + e);
				return;
			}
		}
		var readMs:Float = (haxe.Timer.stamp() - tRead) * 1000.0;
		if (readMs > 40.0)
			plog('[ChartCache] block ' + b + ' read took ' + Std.int(readMs) + 'ms (sync, notes='
				+ n + ') -- prefetch missed');

		var inp = new BytesInput(bytes, 0, bytes.length);
		var ct:Vector<Int> = (cc > 0) ? new Vector<Int>(cc) : null;
		var cs:Vector<Int> = (cc > 0) ? new Vector<Int>(cc) : null;
		var cp:Vector<Int> = (cc > 0) ? new Vector<Int>(cc) : null;
		for (i in 0...cc)
		{
			ct[i] = inp.readInt32();
			cs[i] = inp.readInt32();
			cp[i] = inp.readInt32();
		}
		var t:Vector<Int> = new Vector<Int>(n);
		var su:Vector<Int> = new Vector<Int>(n);
		var pk:Vector<Int> = new Vector<Int>(n);
		for (i in 0...n)
		{
			t[i] = inp.readInt32();
			su[i] = inp.readInt32();
			pk[i] = inp.readInt32();
		}
		bytes = null;
		inp = null;
		// 旧窗口降级成「上一块」
		if (winBlock >= 0)
		{
			winPrevBlock = winBlock;
			winPrevFirst = winFirst;
			winPrevN = winN;
			winPrevT = winTimes;
			winPrevS = winSus;
			winPrevP = winPacks;
		}
		carryCount = cc;
		carryTimes = ct;
		carrySus = cs;
		carryPacks = cp;
		winTimes = t;
		winSus = su;
		winPacks = pk;
		winFirst = base;
		winN = n;
		winBlock = b;
		prefetch(b + 1);
	}

	/** 后台预读（v169）：不再是「单槽 + 一次性线程」。
	 *  旧实现每次换块都新建一个线程、只读一块，主线程一旦抢在它前面就得同步读盘
	 *  （1000 万/块 = 120MB ≈ 1~3 秒），表现就是周期性 0 帧。
	 *  现在：一个常驻线程 + 互斥队列，一次排 ahead 块，主线程换块时优先从队列取。 */
	static var preQueue:Array<Int> = [];
	static var preStore:Map<Int, Bytes> = new Map();
	static var preLock:sys.thread.Mutex = new sys.thread.Mutex();
	static var preAlive:Bool = false;

	/** 预读深度：块越大排得越少，避免把内存吃光 */
	static function preAheadFor(b:Int):Int
	{
		var n:Int = blockNotes(b);
		if (n >= 2000000) return 1;
		if (n >= 400000) return 2;
		return 4;
	}

	static function prefetch(b:Int):Void
	{
		if (!chunked || b < 0 || b >= blockCount) return;
		var ahead:Int = preAheadFor(b);
		preLock.acquire();
		for (i in 0...ahead)
		{
			var k:Int = b + i;
			if (k >= blockCount) break;
			if (k <= winBlock) continue;
			if (preStore.exists(k) || preQueue.indexOf(k) >= 0) continue;
			preQueue.push(k);
		}
		preLock.release();
		startPreWorker();
	}

	static function startPreWorker():Void
	{
		if (preAlive) return;
		preAlive = true;
		sys.thread.Thread.create(function()
		{
			while (true)
			{
				var k:Int = -1;
				preLock.acquire();
				if (preQueue.length > 0) k = preQueue.shift();
				preLock.release();
				if (k < 0)
				{
					Sys.sleep(0.004);
					continue;
				}
				try
				{
					var n:Int = blockNotes(k);
					var cc:Int = blockCarry(k);
					if (n <= 0) continue;
					var fin = File.read(multiPart ? partPathOf(k) : winPath, true);
					fin.seek(blockOffInt(k), SeekBegin);
					var bytes:Bytes = fin.read((n + cc) * 12);
					fin.close();
					preLock.acquire();
					preStore.set(k, bytes);
					prunePre();
					preLock.release();
				}
				catch (e:Dynamic) {}
			}
		});
	}

	/** 锁内调用：丢掉已经过时的预读块，避免长时间播放后旧块堆在内存里 */
	static function prunePre():Void
	{
		var drop:Array<Int> = [];
		for (k in preStore.keys())
			if (k <= winBlock) drop.push(k);
		for (k in drop)
			preStore.remove(k);
	}

	/** 清空预读缓存（换谱/退出时调用，防止旧块占着内存） */
	public static function clearPre():Void
	{
		preLock.acquire();
		preQueue = [];
		preStore = new Map();
		preLock.release();
		preBlock = -1;
		preBytes = null;
	}

	public static inline function inWindow(i:Int):Bool
	{
		return (i >= winFirst && i < winFirst + winN) || (i >= winPrevFirst && i < winPrevFirst + winPrevN);
	}

	public static inline function ensure(i:Int):Void
	{
		if (!inWindow(i)) loadBlock(blockOf(i));
	}

	/** 全局下标取 time，分块态自动换块 */
	public static inline function T(i:Int):Int
	{
		if (!chunked) return times[i];
		ensure(i);
		if (i >= winFirst && i < winFirst + winN) return winTimes[i - winFirst];
		return winPrevT[i - winPrevFirst];
	}

	public static inline function S(i:Int):Int
	{
		if (!chunked) return susLens[i];
		ensure(i);
		if (i >= winFirst && i < winFirst + winN) return winSus[i - winFirst];
		return winPrevS[i - winPrevFirst];
	}

	public static inline function P(i:Int):Int
	{
		if (!chunked) return packs[i];
		ensure(i);
		if (i >= winFirst && i < winFirst + winN) return winPacks[i - winFirst];
		return winPrevP[i - winPrevFirst];
	}

	/** 第一个 time > tEnd 的下标（分块态按块二分，不整表扫） */
	public static function upperBound(from:Int, tEnd:Float):Int
	{
		if (total <= 0) return 0;
		if (from < 0) from = 0;
		if (!chunked)
		{
			var lo:Int = from;
			var hi:Int = total - 1;
			var res:Int = total;
			while (lo <= hi)
			{
				var mid:Int = (lo + hi) >> 1;
				if (times[mid] <= tEnd) lo = mid + 1;
				else { res = mid; hi = mid - 1; }
			}
			return res;
		}

		var b:Int = blockOf(from >= total ? total - 1 : from);
		while (b < blockCount)
		{
			if (blockFirst[b] <= tEnd)
			{
				loadBlock(b);
				var base:Int = blockBase[b];
				var n:Int = blockNotes(b);
				var lo:Int = (from > base) ? (from - base) : 0;
				var hi:Int = n - 1;
				var res:Int = n;
				while (lo <= hi)
				{
					var mid:Int = (lo + hi) >> 1;
					if (winTimes[mid] <= tEnd) lo = mid + 1;
					else { res = mid; hi = mid - 1; }
				}
				if (res < n) return base + res;
				from = base + n;
				b++;
			}
			else return (from > blockBase[b]) ? from : blockBase[b];
		}
		return total;
	}

	/** 当前块 carry 区（跨块长条的头）：t=头时间, s=长条长度, p=pack */
	public static inline function carryT(k:Int):Int
	{
		return (carryTimes == null) ? 0 : carryTimes[k];
	}

	public static inline function carryS(k:Int):Int
	{
		return (carrySus == null) ? 0 : carrySus[k];
	}

	public static inline function carryP(k:Int):Int
	{
		return (carryPacks == null) ? 0 : carryPacks[k];
	}

	/** 离开歌曲时把窗口放掉，避免大块常驻 */
	public static function releaseBlocks():Void
	{
		winTimes = null;
		winSus = null;
		winPacks = null;
		winPrevT = null;
		winPrevS = null;
		winPrevP = null;
		winPrevBlock = -1;
		winPrevN = 0;
		carryTimes = null;
		carrySus = null;
		carryPacks = null;
		carryCount = 0;
		winBlock = -1;
		winFirst = 0;
		winN = 0;
		preBlock = -1;
		preBusy = false;
		clearPre();
	}

	/** 分块落盘：头 + 块表 + 块数据，边写边回填块表 */
	/**
	 * v7 分卷写盘。
	 * 为什么必须分卷：Haxe 的 FileInput.seek(pos:Int) 是 32 位，单文件超过 2.147GB 就没法定位，
	 * 而 2.5 亿颗的谱面是 2.8GB。这里把数据切成 <label>.hccp0/.hccp1/...，每卷 ≤ 1.8GB，
	 * 块表里存「卷号 + 卷内 32 位偏移」，读的时候各卷独立 seek，永远不越 32 位。
	 * 头文件 <label>.hcc 最后写，块表一次成型，不需要回填。
	 */
	static function writeParts(path:String, prefix:Bytes, totalNotes:Int,
		timeArr:Vector<Int>, susArr:Vector<Int>, packArr:Vector<Int>, order:Vector<Int>):Void
	{
		// 写成和读取端一致的块大小（chosenBlock），否则新缓存会是 1000 万/块，
		// 单块 120MB、读一次 1~3 秒 —— 就是那个「0 帧再回满」的根源。
		var bs:Int = chosenBlock();
		if (bs < 1000) bs = 1000;
		var bc:Int = Std.int((totalNotes + bs - 1) / bs);
		if (bc < 1) bc = 1;

		var stem:String = path.substr(0, path.length - 4);

		// 清掉上一次留下的分卷，避免新旧两批混着读
		var old:Int = 0;
		while (old < 4096 && FileSystem.exists(stem + '.hccp' + old))
		{
			try FileSystem.deleteFile(stem + '.hccp' + old) catch (e:Dynamic) {}
			old++;
		}

		var tFirst = new Vector<Int>(bc);
		var tBase = new Vector<Int>(bc);
		var tCount = new Vector<Int>(bc);
		var tCarry = new Vector<Int>(bc);
		var tPart = new Vector<Int>(bc);
		var tOff = new Vector<Int>(bc);

		var lookback:Int = 200000;
		var curPart:Int = 0;
		var fout = File.write(stem + '.hccp0', true);
		var partPos:Float = 0;

		for (b in 0...bc)
		{
			var base:Int = b * bs;
			var n:Int = totalNotes - base;
			if (n > bs) n = bs;
			var firstK:Int = (order == null) ? base : order[base];
			var firstT:Int = timeArr[firstK];

			// ---- carry 区：上一块里「头在本块之前、尾巴伸进本块」的长条 ----
			var carryIdx:Array<Int> = [];
			if (b > 0 && ClientPrefs.data.chunkCarry)
			{
				var from:Int = base - lookback;
				if (from < 0) from = 0;
				var k:Int = from;
				while (k < base)
				{
					var src:Int = (order == null) ? k : order[k];
					var sus:Int = susArr[src];
					if (sus > 0 && timeArr[src] + sus > firstT) carryIdx.push(src);
					k++;
				}
				if (carryIdx.length > 4096) carryIdx = carryIdx.slice(carryIdx.length - 4096);
			}

			var need:Float = (carryIdx.length + n) * 12;
			if (partPos + need > PART_MAX && partPos > 0)
			{
				fout.close();
				curPart++;
				fout = File.write(stem + '.hccp' + curPart, true);
				partPos = 0;
			}

			tFirst[b] = firstT;
			tBase[b] = base;
			tCount[b] = n;
			tCarry[b] = carryIdx.length;
			tPart[b] = curPart;
			tOff[b] = Std.int(partPos);

			for (src in carryIdx)
			{
				fout.writeInt32(timeArr[src]);
				fout.writeInt32(susArr[src]);
				fout.writeInt32(packArr[src]);
			}
			for (k in 0...n)
			{
				var src:Int = (order == null) ? (base + k) : order[base + k];
				fout.writeInt32(timeArr[src]);
				fout.writeInt32(susArr[src]);
				fout.writeInt32(packArr[src]);
			}
			partPos += need;
		}
		fout.close();

		var hout = File.write(path, true);
		hout.write(prefix);
		hout.writeDouble(totalNotes);
		hout.writeInt32(bs);
		hout.writeInt32(bc);
		hout.writeInt32(curPart + 1);
		for (b in 0...bc)
		{
			hout.writeInt32(tFirst[b]);
			hout.writeInt32(tBase[b]);
			hout.writeInt32(tCount[b]);
			hout.writeInt32(tCarry[b]);
			hout.writeInt32(tPart[b]);
			hout.writeInt32(tOff[b]);
		}
		hout.close();
	}
}
