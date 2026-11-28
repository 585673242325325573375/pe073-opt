package backend;

import haxe.ds.Vector;
import haxe.io.Bytes;
import haxe.io.BytesInput;
import haxe.io.BytesOutput;
import sys.io.File;
import sys.FileSystem;

/**
 * 谱面二进制缓存（HCC1）—— 把千万级 note 的 JSON 谱面，
 * 从「解析后的 Dynamic 树（10GB 级）」变成「定长整型表（约 12B/note）」，
 * 并让 PlayState 按时间窗口懒实例化 Note 对象。
 *
 * 内存账（2500 万 note）：
 *   整型表 3 × Int32 × 25.3M ≈ 303MB
 *   Note 对象只保留前后几秒窗口，约 200–400MB
 *   → 稳态 1GB 上下（原版会为每一个 note 建 FlxSprite，10GB+）
 *
 * 文件位置：mods/cache/<folder>_<song>.hcc
 */
class ChartCache
{
	public static var active:Bool = false;

	public static var times:Vector<Int>;   // strumTime（毫秒）
	public static var susLens:Vector<Int>; // 长条长度（毫秒）
	public static var packs:Vector<Int>;  // data | type<<3 | mustPress<<13 | gfNote<<14

	public static var total:Int = 0;
	public static var cursor:Int = 0; // 下一个待实例化的 note
	public static var types:Array<String> = [];

	public static var sectionCount:Int = 0;
	public static var sections:Array<Dynamic> = null; // {startTime, lengthInSteps, bpm, flags}
	public static var metaSong:String = '';
	public static var metaBpm:Float = 0;
	public static var metaSpeed:Float = 1;
	public static var metaPlayer1:String = 'bf';
	public static var metaPlayer2:String = 'dad';
	public static var metaGF:String = 'gf';
	public static var metaStage:String = '';
	public static var metaVoices:Bool = true;
	public static var metaRGB:Bool = false;

	static inline var MAGIC:Int = 0x48434331; // 'HCC1'
	static inline var VERSION:Int = 1;

	// 0.1–0.3.2 旧谱面的数字型 noteType，与 ChartingState.noteTypeList 保持一致（不 import 编辑器，避免循环依赖）
	static var oldNoteTypeList:Array<String> = ['', 'Alt Animation', 'Hey!', 'Hurt Note', 'GF Sing', 'No Animation'];

	// ---------------------------------------------------------------- 路径

	public static function cachePath(key:String):String
	{
		var safe:String = key.split('/').join('_');
		#if MODS_ALLOWED
		return Paths.mods('cache/' + safe + '.hcc');
		#else
		return 'cache/' + safe + '.hcc';
		#end
	}

	public static function exists(key:String):Bool
	{
		#if MODS_ALLOWED
		return FileSystem.exists(cachePath(key));
		#else
		return false;
		#end
	}

	// ---------------------------------------------------------------- 写

	public static function saveFrom(key:String, songJson:Dynamic):Void
	{
		#if MODS_ALLOWED
		try
		{
			var path:String = cachePath(key);
			var dir:String = 'mods/cache';
			if (!FileSystem.exists(dir)) FileSystem.createDirectory(dir);

			var secs:Array<Dynamic> = songJson.notes;
			var noteTotal:Int = 0;
			var typeTable:Array<String> = [];
			var typeIndex:Map<String, Int> = new Map<String, Int>();

			// 第一遍：统计 + 收集 noteType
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

			// 类型表
			out.writeInt32(typeTable.length);
			for (t in typeTable) writeStr(out, t);

			// 分节表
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

			// 第二遍：扁平表
			var timeArr:Vector<Int> = new Vector<Int>(noteTotal);
			var susArr:Vector<Int> = new Vector<Int>(noteTotal);
			var packArr:Vector<Int> = new Vector<Int>(noteTotal);
			var idx:Int = 0;

			for (sec in secs)
			{
				var sn:Array<Dynamic> = sec.sectionNotes;
				if (sn == null) continue;
				var mustHit:Bool = sec.mustHitSection == true;
				var gfSec:Bool = sec.gfSection == true;
				for (n in sn)
				{
					var d:Int = Std.int(n[1]);
					var noteData:Int = d % 4;
					var mustPress:Bool = mustHit;
					if (d > 3) mustPress = !mustHit;
					var gfNote:Bool = gfSec && d < 4;

					var raw:Dynamic = n[3];
					var t:String = Std.isOfType(raw, String) ? raw : oldNoteTypeList[Std.int(raw)];
					if (t == null) t = '';
					var ti:Int = typeIndex.exists(t) ? typeIndex.get(t) : 0;

					timeArr[idx] = Std.int(n[0]);
					susArr[idx] = Std.int(n[2] == null ? 0 : n[2]);
					packArr[idx] = (noteData & 7) | ((ti & 1023) << 3) | (mustPress ? (1 << 13) : 0) | (gfNote ? (1 << 14) : 0);
					idx++;
				}
			}

			for (i in 0...noteTotal)
			{
				out.writeInt32(timeArr[i]);
				out.writeInt32(susArr[i]);
				out.writeInt32(packArr[i]);
			}

			File.saveBytes(path, out.getBytes());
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

	static function readStr(input:BytesInput):String
	{
		var len:Int = input.readInt32();
		var b = new StringBuf();
		for (i in 0...len) b.add(String.fromCharCode(input.readByte()));
		return b.toString();
	}

	// ---------------------------------------------------------------- 读

	/**
	 * 载入缓存并构造骨架 SwagSong（分节表保留，sectionNotes 为空）。
	 * 成功返回可用于 SONG 的对象；失败返回 null。
	 */
	public static function boot(key:String):Dynamic
	{
		#if MODS_ALLOWED
		try
		{
			var bytes = File.getBytes(cachePath(key));
			var input = new BytesInput(bytes, 0, bytes.length);

			if (input.readInt32() != MAGIC) throw 'bad magic';
			if (input.readInt32() != VERSION) throw 'bad version';

			metaSong = readStr(input);
			metaBpm = input.readFloat();
			metaSpeed = input.readFloat();
			metaPlayer1 = readStr(input);
			metaPlayer2 = readStr(input);
			metaGF = readStr(input);
			metaStage = readStr(input);
			metaVoices = input.readByte() == 1;
			metaRGB = input.readByte() == 1;

			var typeCount:Int = input.readInt32();
			types = [];
			for (i in 0...typeCount) types.push(readStr(input));

			sectionCount = input.readInt32();
			sections = [];
			for (i in 0...sectionCount)
			{
				var st:Float = input.readFloat();
				var lis:Int = input.readInt32();
				var bpm:Float = input.readFloat();
				var flags:Int = input.readInt32();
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
			}

			total = input.readInt32();
			times = new Vector<Int>(total);
			susLens = new Vector<Int>(total);
			packs = new Vector<Int>(total);

			for (i in 0...total)
			{
				times[i] = input.readInt32();
				susLens[i] = input.readInt32();
				packs[i] = input.readInt32();
			}

			bytes = null;
			cursor = 0;
			active = total > 0;
			trace('[ChartCache] loaded ' + total + ' notes from cache');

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
			events: [],
			bpm: metaBpm,
			needsVoices: metaVoices,
			speed: metaSpeed,
			player1: metaPlayer1,
			player2: metaPlayer2,
			gfVersion: metaGF,
			stage: metaStage,
			disableNoteRGB: metaRGB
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
		types = [];
	}
}
