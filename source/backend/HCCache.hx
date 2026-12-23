package backend;

import Section.SwagSection;
import Song.SwagSong;

/**
 * HCC 谱面二进制缓存读取器（HCC1 v3）
 *
 * 缓存由 HccConverter/hcc_conv.py 生成，格式（小端）：
 *   i32 magic 'HCC1' | i32 version=3
 *   str song | f32 bpm | f32 speed | str player1 | str player2 | str gfVersion | str stage
 *   u8 needsVoices | u8 disableNoteRGB
 *   str arrowSkin | str splashSkin | str gameOverChar | str gameOverSound | str gameOverLoop | str gameOverEnd
 *   str eventsJson
 *   i32 typeCount | [str] noteType 表
 *   i32 sectionCount | [f32 startTime, i32 lengthInSteps, f32 bpm, i32 flags]
 *   i32 totalNotes | [i32 time, i32 susLength, i32 pack]
 *
 * pack 位布局：
 *   bit0-2   noteData(0-3，玩家/对手一侧的轨道号)
 *   bit3-12  noteType 索引
 *   bit13    mustPress
 *   bit14    gfNote
 *   bit15-24 分节索引
 *
 * 目录约定：mods/cache/<folder>__<song>/<label>.hcc
 */
class HCCache
{
	public static inline var MAGIC:Int = 0x48434331; // 'HCC1'
	public static inline var SUPPORTED_VERSION:Int = 3;

	public static var lastError:String = '';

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

	static inline function readStr(inp:haxe.io.BytesInput):String
	{
		var len:Int = inp.readInt32();
		if (len <= 0) return '';
		return inp.read(len).toString();
	}

	/** 读取 .hcc 并还原成 SwagSong；失败返回 null，原因写进 lastError */
	public static function load(path:String):SwagSong
	{
		lastError = '';
		try
		{
			var bytes:haxe.io.Bytes = sys.io.File.getBytes(path);
			var inp:haxe.io.BytesInput = new haxe.io.BytesInput(bytes, 0, bytes.length);
			inp.bigEndian = false;

			var magic:Int = inp.readInt32();
			if (magic != MAGIC)
			{
				lastError = 'magic mismatch (' + magic + ')';
				return null;
			}

			var ver:Int = inp.readInt32();
			if (ver != SUPPORTED_VERSION)
			{
				lastError = 'unsupported version ' + ver + ' (need ' + SUPPORTED_VERSION + ')';
				return null;
			}

			var songName:String = readStr(inp);
			var bpm:Float = inp.readFloat();
			var speed:Float = inp.readFloat();
			var player1:String = readStr(inp);
			var player2:String = readStr(inp);
			var gfVersion:String = readStr(inp);
			var stage:String = readStr(inp);
			var needsVoices:Bool = inp.readByte() != 0;
			var disableNoteRGB:Bool = inp.readByte() != 0;
			var arrowSkin:String = readStr(inp);
			var splashSkin:String = readStr(inp);
			var gameOverChar:String = readStr(inp);
			var gameOverSound:String = readStr(inp);
			var gameOverLoop:String = readStr(inp);
			var gameOverEnd:String = readStr(inp);
			var eventsJson:String = readStr(inp);

			var typeCount:Int = inp.readInt32();
			var types:Array<String> = [];
			for (i in 0...typeCount) types.push(readStr(inp));

			var secCount:Int = inp.readInt32();
			var sections:Array<SwagSection> = [];
			for (i in 0...secCount)
			{
				var startTime:Float = inp.readFloat();
				var lengthInSteps:Int = inp.readInt32();
				var secBpm:Float = inp.readFloat();
				var flags:Int = inp.readInt32();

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

			var total:Int = inp.readInt32();
			for (n in 0...total)
			{
				var t:Int = inp.readInt32();
				var sus:Int = inp.readInt32();
				var pack:Int = inp.readInt32();

				var noteData:Int = pack & 7;
				var typeIdx:Int = (pack >> 3) & 1023;
				var mustPress:Bool = ((pack >> 13) & 1) != 0;
				var secIdx:Int = (pack >> 15) & 1023;

				if (secIdx < 0 || secIdx >= sections.length) secIdx = (sections.length > 0 ? sections.length - 1 : 0);
				if (sections.length < 1) continue;

				var sec:SwagSection = sections[secIdx];
				// 还原成谱面原始的 0-7 轨道号：0-3 属于 mustHitSection 一侧，4-7 属于另一侧
				var rawData:Int = (sec.mustHitSection == mustPress) ? noteData : noteData + 4;
				var tStr:String = (typeIdx >= 0 && typeIdx < types.length) ? types[typeIdx] : '';
				sec.sectionNotes.push([t, rawData, sus, tStr]);
			}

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
			return null;
		}
	}
}