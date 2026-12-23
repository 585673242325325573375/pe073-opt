package backend;

import Section.SwagSection;
import Song.SwagSong;

/**
 * HCC 谱面二进制缓存读取器（HCC1 v5，兼容 v3）
 *
 * 缓存由 HccConverter/hcc_conv.py 生成，格式（小端）：
 *   i32 magic 'HCC1' | i32 version=5（或 3）
 *   str song | f32 bpm | f32 speed | str player1 | str player2 | str gfVersion | str stage
 *   u8 needsVoices | u8 disableNoteRGB
 *   str arrowSkin | str splashSkin | str gameOverChar | str gameOverSound | str gameOverLoop | str gameOverEnd
 *   str eventsJson
 *   i32 typeCount | [str] noteType 表
 *   i32 sectionCount | [f32 startTime, i32 lengthInSteps, f32 bpm, i32 flags]
 *   i32 totalNotes | totalNotes x [i32 timeMs, i32 susLength, i32 pack]
 *
 * pack 位布局（v5 起）：
 *   bit0-2    noteData(0-3，玩家/对手一侧的轨道号)
 *   bit3-12   noteType 索引
 *   bit13     mustPress
 *   bit14     gfNote
 *   bit15-24  分节索引
 *   bit25-31  亚毫秒余数（7 bit，1/128 ms ≈ 7.8µs；v3 文件该段恒为 0）
 *
 * 目录约定：mods/cache/<folder>__<song>/<label>.hcc
 *
 * 注意：
 *   - 用 File.read 流式读，不用 File.getBytes：单文件超 2GB 时 Int 长度会溢出。
 *   - 本读取器会把谱面完整展开成 SwagSong，所以对 totalNotes 设了硬上限；
 *     超限直接拒绝并回退 JSON，避免打爆内存。亿级谱面需要 v6/v7 流式游标方案。
 */
class HCCache
{
	public static inline var MAGIC:Int = 0x48434331; // 'HCC1'
	public static inline var VERSION:Int = 5;
	public static inline var VERSION_LEGACY:Int = 3;

	/** 展开成 SwagSong 的音符数上限（超了拒绝加载，回退 JSON） */
	public static var maxMaterialize:Int = 3000000;

	public static var lastError:String = '';
	public static var lastVersion:Int = 0;

	public static function sanitize(name:String):String
	{
		if (name == null) return '_';
		var out = new StringBuf();
		for (i in 0...name.length)
		{
			var ch = name.charAt(i);
			var c = name.charCodeAt(i);
			var ok = (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || ch == '-' || ch == '_' || ch == '.';
			out.add(ok ? ch : '_');
		}
		var s = out.toString();
		return s.length > 0 ? s : '_';
	}

	public static function groupKey(folder:String, song:String):String
	{
		return sanitize(folder.toLowerCase()) + '__' + sanitize(song.toLowerCase());
	}

	public static function dirFor(folder:String, song:String):String
	{
		return 'mods/cache/' + groupKey(folder, song);
	}

	/** 找到可用缓存文件；没有则返回 null */
	public static function findCache(folder:String, song:String):String
	{
		if (folder == null || song == null) return null;
		var dir:String = dirFor(folder, song);
		if (!sys.FileSystem.exists(dir) || !sys.FileSystem.isDirectory(dir)) return null;

		var prefer:String = ClientPrefs.hccCacheArchive;
		if (prefer != null && prefer.length > 0 && prefer != 'auto')
		{
			var p:String = dir + '/' + sanitize(prefer) + '.hcc';
			if (sys.FileSystem.exists(p)) return p;
		}

		var auto:String = dir + '/auto.hcc';
		if (sys.FileSystem.exists(auto)) return auto;

		var files:Array<String> = sys.FileSystem.readDirectory(dir);
		for (f in files)
		{
			if (f != null && StringTools.endsWith(f, '.hcc')) return dir + '/' + f;
		}
		return null;
	}

	static inline function readStr(f:sys.io.FileInput):String
	{
		var len:Int = f.readInt32();
		if (len <= 0) return '';
		return f.read(len).toString();
	}

	/** 读取 .hcc 并还原成 SwagSong；失败返回 null，原因写进 lastError */
	public static function load(path:String):SwagSong
	{
		lastError = '';
		lastVersion = 0;

		var f:sys.io.FileInput = null;
		try
		{
			f = sys.io.File.read(path, true);
			f.bigEndian = false;

			var magic:Int = f.readInt32();
			if (magic != MAGIC)
			{
				lastError = 'magic mismatch (' + magic + ')';
				f.close();
				return null;
			}

			var ver:Int = f.readInt32();
			lastVersion = ver;
			if (ver != VERSION && ver != VERSION_LEGACY)
			{
				lastError = 'unsupported version ' + ver + ' (need ' + VERSION + ' or ' + VERSION_LEGACY + ')';
				f.close();
				return null;
			}

			var songName:String = readStr(f);
			var bpm:Float = f.readFloat();
			var speed:Float = f.readFloat();
			var player1:String = readStr(f);
			var player2:String = readStr(f);
			var gfVersion:String = readStr(f);
			var stage:String = readStr(f);
			var needsVoices:Bool = f.readByte() != 0;
			var disableNoteRGB:Bool = f.readByte() != 0;
			var arrowSkin:String = readStr(f);
			var splashSkin:String = readStr(f);
			var gameOverChar:String = readStr(f);
			var gameOverSound:String = readStr(f);
			var gameOverLoop:String = readStr(f);
			var gameOverEnd:String = readStr(f);
			var eventsJson:String = readStr(f);

			var typeCount:Int = f.readInt32();
			var types:Array<String> = [];
			for (i in 0...typeCount) types.push(readStr(f));

			var secCount:Int = f.readInt32();
			var sections:Array<SwagSection> = [];
			for (i in 0...secCount)
			{
				var startTime:Float = f.readFloat();
				var lengthInSteps:Int = f.readInt32();
				var secBpm:Float = f.readFloat();
				var flags:Int = f.readInt32();

				sections.push({
					sectionNotes: [],
					sectionBeats: (lengthInSteps > 0 ? lengthInSteps / 4 : 4),
					typeOfSection: (flags >> 4) & 15,
					mustHitSection: (flags & 1) != 0,
					gfSection: (flags & 8) != 0,
					bpm: secBpm,
					changeBPM: (flags & 2) != 0,
					altAnim: (flags & 4) != 0,
					crossFade: false
				});
			}

			var total:Int = f.readInt32();
			if (total < 0)
			{
				lastError = 'bad note count ' + total;
				f.close();
				return null;
			}
			if (total > maxMaterialize)
			{
				lastError = 'note count ' + total + ' exceeds materialize cap ' + maxMaterialize
					+ ' (v6/v7 streaming cache required for this size)';
				f.close();
				return null;
			}
			if (sections.length < 1)
			{
				lastError = 'chart has no sections';
				f.close();
				return null;
			}

			// 分段读，避免 total*12 溢出 Int
			var segSize:Int = 500000;
			var idx:Int = 0;
			while (idx < total)
			{
				var cnt:Int = total - idx;
				if (cnt > segSize) cnt = segSize;
				var nb:Int = cnt * 12;
				var seg:haxe.io.Bytes = f.read(nb);
				var inp:haxe.io.BytesInput = new haxe.io.BytesInput(seg, 0, nb);
				inp.bigEndian = false;

				for (j in 0...cnt)
				{
					var tMs:Int = inp.readInt32();
					var sus:Int = inp.readInt32();
					var pack:Int = inp.readInt32();

					var noteData:Int = pack & 7;
					var typeIdx:Int = (pack >> 3) & 1023;
					var mustPress:Bool = ((pack >> 13) & 1) != 0;
					var secIdx:Int = (pack >> 15) & 1023;
					var subMs:Int = (pack >>> 25) & 127;

					if (secIdx < 0 || secIdx >= sections.length) secIdx = sections.length - 1;
					var sec:SwagSection = sections[secIdx];

					// 还原成谱面原始的 0-7 轨道号：0-3 属于 mustHitSection 一侧，4-7 属于另一侧
					var rawData:Int = (sec.mustHitSection == mustPress) ? noteData : noteData + 4;
					var tStr:String = (typeIdx >= 0 && typeIdx < types.length) ? types[typeIdx] : '';
					var t:Float = (subMs > 0) ? (tMs + subMs / 128.0) : tMs;

					sec.sectionNotes.push([t, rawData, sus, tStr]);
				}
				seg = null;
				inp = null;
				idx += cnt;
			}
			f.close();
			f = null;

			var events:Array<Dynamic> = [];
			if (eventsJson != null && eventsJson.length > 1)
			{
				try
				{
					var parsed:Dynamic = haxe.format.JsonParser.parse(eventsJson);
					if (parsed != null && Std.isOfType(parsed, Array)) events = cast parsed;
				}
				catch (e:Dynamic)
				{
					events = [];
				}
			}

			var song:SwagSong = cast {
				song: songName,
				notes: sections,
				events: events,
				bpm: bpm,
				needsVoices: needsVoices,
				speed: speed,
				player1: player1,
				player2: player2,
				gfVersion: gfVersion,
				stage: stage,
				gameOverChar: gameOverChar,
				gameOverSound: gameOverSound,
				gameOverLoop: gameOverLoop,
				gameOverEnd: gameOverEnd,
				disableNoteRGB: disableNoteRGB,
				arrowSkin: arrowSkin,
				splashSkin: splashSkin,
				songCredit: '',
				songCreditBarPath: '',
				songCreditIcon: '',
				event7: '',
				event7Value: '',
				windowName: '',
				specialAudioName: '',
				specialEventsName: ''
			};

			return song;
		}
		catch (e:Dynamic)
		{
			lastError = Std.string(e);
			if (f != null)
			{
				try f.close() catch (e2:Dynamic) {};
			}
			return null;
		}
	}
}
