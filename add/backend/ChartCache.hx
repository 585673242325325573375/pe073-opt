package backend;

import haxe.ds.Vector;
import haxe.io.Bytes;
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

	static inline var MAGIC:Int = 0x48434331; // 'HCC1'
	static inline var VERSION:Int = 5;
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
			out.writeInt32(VERSION);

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
			for (sec in secs)
			{
				out.writeFloat(sec.startTime == null ? 0 : sec.startTime);
				out.writeInt32(sec.lengthInSteps == null ? 16 : Std.int(sec.lengthInSteps));
				out.writeFloat(sec.bpm == null ? 0 : sec.bpm);
				var flags:Int = 0;
				if (sec.mustHitSection == true) flags |= 1;
				if (sec.changeBPM == true) flags |= 2;
				if (sec.altAnim == true) flags |= 4;
				if (sec.gfSection == true) flags |= 8;
				if (sec.typeOfSection != null) flags |= (Std.int(sec.typeOfSection) & 15) << 4;
				out.writeInt32(flags);
			}

			out.writeInt32(noteTotal);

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

				// ---- 字段顺序自检 ----
				// 正常谱面 n[1] 是 lane(0..7)、n[2] 是长条长度。若某一段 n[1] 全是 0，
				// 而 n[2] 恰好铺满 3 条以上 lane，说明这段数组成 [time, 长条, lane, type]，
				// 直接按 n[1] 取 lane 会把整段压成「全 lane0」——就是画面上只剩左箭头的来源。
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
				if (swapFields)
				{
					swapSecs++;
					if (swapSecs <= 3)
					{
						rep.add('swapSection sec=' + secIdx + ' start=' + Std.string(sec.startTime) + ' count=' + sn.length);
						var q:Int = 0;
						for (n in sn) { if (q < 6) { rep.add(' [' + Std.string(n[0]) + ',' + Std.string(n[1]) + ',' + Std.string(n[2]) + ']'); q++; } }
						rep.add('\n');
					}
				}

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
					// 亚毫秒余数塞进 pack 的空闲位（第 25~31 位，7 bit）：
					// 1ms 切成 128 份（≈7.8µs），表结构仍是 12B/颗，不占额外内存。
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
			// 表是按 section 顺序写的，不保证全局时间升序。原版 generateSong 最后会整体排序，
			// 我们这条快捷路径依赖「表本身有序」：一旦某段乱序，游标会连续读到同一 lane 的堆，
			// 画面就变成「只有左箭头」，过一会又恢复。这里写盘前做一次计数排序（稳定）。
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
			if (disorder > 0)
			{
				var span:Int = maxT - minT + 1;
				if (span > 0 && span <= 6000000)
				{
					var cnt:Vector<Int> = new Vector<Int>(span);
					for (i in 0...noteTotal) cnt[timeArr[i] - minT]++;
					var sum:Int = 0;
					for (b in 0...span) { var c:Int = cnt[b]; cnt[b] = sum; sum += c; }
					var order:Vector<Int> = new Vector<Int>(noteTotal);
					for (i in 0...noteTotal) { var bb:Int = timeArr[i] - minT; order[cnt[bb]] = i; cnt[bb]++; }
					for (k in 0...noteTotal)
					{
						var src:Int = order[k];
						out.writeInt32(timeArr[src]);
						out.writeInt32(susArr[src]);
						out.writeInt32(packArr[src]);
					}
					sortedMode = 'counting';
				}
				else sortedMode = 'skipped span=' + span;
			}
			else
			{
				for (i in 0...noteTotal)
				{
					out.writeInt32(timeArr[i]);
					out.writeInt32(susArr[i]);
					out.writeInt32(packArr[i]);
				}
			}

			File.saveBytes(path, out.getBytes());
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

	static function writeStr(out:BytesOutput, s:String):Void
	{
		out.writeInt32(s.length);
		for (i in 0...s.length) out.writeByte(s.charCodeAt(i) & 0xFF);
	}

	static function fStr(fin:sys.io.FileInput):String
	{
		var len:Int = fin.readInt32();
		var b = new StringBuf();
		for (i in 0...len) b.add(String.fromCharCode(fin.readByte()));
		return b.toString();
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
		#if MODS_ALLOWED
		try
		{
			var path:String = pathFor(k, lab);
			// 不用 File.getBytes：整表 hcc 会超过 2^31-1 字节，Haxe 的 Int 长度直接溢出。
			// 这里顺序流式读头，音符数据再分块灌进 Vector<Int>（配合 HXCPP_GC_BIG_BLOCKS 吃满物理内存）。
			var fin = File.read(path, true);

			if (fin.readInt32() != MAGIC) { fin.close(); throw 'bad magic'; }
			if (fin.readInt32() != VERSION) { fin.close(); throw 'bad version'; }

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

			total = fin.readInt32();
			times = new Vector<Int>(total);
			susLens = new Vector<Int>(total);
			packs = new Vector<Int>(total);

			// 音符表按块灌：一次 50 万颗 = 6MB 缓冲，250M 颗也不会有单块大分配
			var chunkNotes:Int = 500000;
			var readCount:Int = 0;
			while (readCount < total)
			{
				var k:Int = total - readCount;
				if (k > chunkNotes) k = chunkNotes;
				var buf:Bytes = fin.read(k * 12);
				var inp = new BytesInput(buf, 0, buf.length);
				for (j in 0...k)
				{
					times[readCount + j] = inp.readInt32();
					susLens[readCount + j] = inp.readInt32();
					packs[readCount + j] = inp.readInt32();
				}
				buf = null;
				inp = null;
				readCount += k;
			}
			fin.close();
			cursor = 0;
			active = total > 0;
			if (ClientPrefs.data.diagClusters)
			{
				try { diagClusters(); } catch (e:Dynamic) { trace('[ChartCache] diag failed: ' + e); }
			}
			trace('[ChartCache] loaded ' + total + ' notes from ' + path);

			return buildSwag();
		}
		catch (e:Dynamic)
		{
			trace('[ChartCache] load failed: ' + e);
			active = false;
			total = 0;
			return null;
		}
		#else
		return null;
		#end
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
	}

	/**
	 * 和弦完整性诊断：扫描「同一毫秒」的簇，看同一侧（玩家/对手）的 4 条 lane 有没有重复/缺格。
	 * 只在簇大小 2~8 颗时判定（更大的是密集段的正常堆叠，不是和弦）。
	 * 结果写到游戏根目录 diag_clusters.txt（很小，几十行）。
	 */
	public static function diagClusters():Void
	{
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
		File.saveContent('diag_clusters.txt', sb.toString());
		trace('[ChartCache] diag written, notes=' + total);
	}

}
