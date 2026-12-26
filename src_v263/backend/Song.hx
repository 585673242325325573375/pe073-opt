package backend;

import haxe.Json;
import haxe.io.Bytes;
import flixel.FlxG;
import lime.utils.Assets;

import backend.Section;
import backend.ChartCache;

typedef SwagSong =
{
	var song:String;
	var notes:Array<SwagSection>;
	var events:Array<Dynamic>;
	var bpm:Float;
	var needsVoices:Bool;
	var speed:Float;

	var player1:String;
	var player2:String;
	var gfVersion:String;
	var stage:String;

	@:optional var gameOverChar:String;
	@:optional var gameOverSound:String;
	@:optional var gameOverLoop:String;
	@:optional var gameOverEnd:String;
	
	@:optional var disableNoteRGB:Bool;

	@:optional var arrowSkin:String;
	@:optional var splashSkin:String;
}

class Song
{
	public var song:String;
	public var notes:Array<SwagSection>;
	public var events:Array<Dynamic>;
	public var bpm:Float;
	public var needsVoices:Bool = true;
	public var arrowSkin:String;
	public var splashSkin:String;
	public var gameOverChar:String;
	public var gameOverSound:String;
	public var gameOverLoop:String;
	public var gameOverEnd:String;
	public var disableNoteRGB:Bool = false;
	public var speed:Float = 1;
	public var stage:String;
	public var player1:String = 'bf';
	public var player2:String = 'dad';
	public var gfVersion:String = 'gf';

	private static function onLoadJson(songJson:Dynamic) // Convert old charts to newest format
	{
		if(songJson.gfVersion == null)
		{
			songJson.gfVersion = songJson.player3;
			songJson.player3 = null;
		}

		if(songJson.events == null)
		{
			songJson.events = [];
			for (secNum in 0...songJson.notes.length)
			{
				var sec:SwagSection = songJson.notes[secNum];

				var i:Int = 0;
				var notes:Array<Dynamic> = sec.sectionNotes;
				var len:Int = notes.length;
				while(i < len)
				{
					var note:Array<Dynamic> = notes[i];
					if(note[1] < 0)
					{
						songJson.events.push([note[0], [[note[2], note[3], note[4]]]]);
						notes.remove(note);
						len = notes.length;
					}
					else i++;
				}
			}
		}
	}

	public function new(song, notes, bpm)
	{
		this.song = song;
		this.notes = notes;
		this.bpm = bpm;
	}

	public static function loadFromJson(jsonInput:String, ?folder:String, ?forceRaw:Bool = false):SwagSong
	{
		// v237（移植 v216 的修法）：只有真的换成另一首谱面才作废「缓存占位」标记。
		// v196 这里是无条件清空，本意是修「关掉 hcc 后换歌，放的还是上一首」，
		// 但副作用是：只要有任何一次载谱（包括加载 events），
		// 「上次是哪个 json 的缓存」这条线就被抹掉了 —— 之后
		// 重置歌曲 / 暂停进设置再回来 / 编辑器退出，全都重挂不上，
		// 表现就是只剩音乐和倒计时，没有谱面。
		var stubFolderNow:String = (folder == null) ? '' : folder;
		if (jsonInput != 'events')
		{
			var sameSongAsStub:Bool = (ChartCache.stubJson.length > 0
				&& ChartCache.stubJson == jsonInput && ChartCache.stubFolder == stubFolderNow);
			if (!sameSongAsStub)
			{
				ChartCache.stubJson = '';
				ChartCache.stubFolder = '';
			}
		}

		// v197：编辑器必须要完整的 sectionNotes。缓存表 / 大谱面瘦身都会把 SONG 换成占位谱，
		// 编辑器拿到它等于一张空谱，保存时还会把空数组写回去。这里在编辑器里一律走完整解析。
		var editorLoad:Bool = (forceRaw == true) || inChartEditor();

		var cacheKey:String = (folder == null || folder.length < 1 ? '' : Paths.formatToSongPath(folder) + '/') + Paths.formatToSongPath(jsonInput);
		#if sys
		if (editorLoad && jsonInput != 'events')
		{
			// 编辑器强制完整解析，大谱面会吃内存 —— 先量一下体积，给条明确提示，别让机器默默卡死
			try
			{
				var ep:String = null;
				#if MODS_ALLOWED
				var emf:String = Paths.modsJson(cacheKey);
				if (FileSystem.exists(emf)) ep = emf;
				#end
				if (ep == null)
				{
					var epf:String = Paths.json(cacheKey);
					if (FileSystem.exists(epf)) ep = epf;
				}
				if (ep != null)
				{
					var esz:Float = FileSystem.stat(ep).size;
					if (esz > 314572800) trace('[ChartEditor] 谱面 ' + Std.int(esz / 1048576) + 'MB，完整解析可能吃满内存');
				}
			}
			catch (e:Dynamic) {}
		}
		#end

		var cacheLabel:String = '';
		// v276：.hcc 缓存两档都能用。它不是「省内存的替代品」，而是把谱面换成定长表 + 按窗口
		// 现场建 Note（spawnCacheNotes，见 PlayState 3806），判定、手打、按键全都照常走，
		// 普通模式开它一样能玩，只是 SONG.notes[i].sectionNotes 会是空的（吃谱面数据的模组看不到）。
		if (!editorLoad && jsonInput != 'events' && ClientPrefs.data.cacheCharts) cacheLabel = ChartCache.resolveLabel(cacheKey);
		// 没走缓存的话，把上一首残留的静态状态清掉，别让 active 挂着把这一首也带成表模式。
		// 注意必须放在 cacheLabel 判定之后：boot 成功后 active 本来就是 true，早清会把刚读的表清没。
		if (cacheLabel.length == 0 && ChartCache.active) ChartCache.clear();
		if (cacheLabel.length > 0)
		{
			var cachedChart:SwagSong = cast ChartCache.boot(cacheKey, cacheLabel);
			if (cachedChart != null && !ChartCache.active)
			{
				// v210b：缓存文件读出来了但总音符数是 0（空表）。拿它当谱面就是「只有音乐和倒计时」。
				// 当成坏缓存丢掉，让它回落 json —— 至少有谱可打。
				trace('[Song] empty hcc table, fallback to json: ' + cacheKey);
				ChartCache.clear();
				cachedChart = null;
			}
			if (cachedChart == null && ChartCache.exists(cacheKey, cacheLabel))
			{
				// v210：重置谱面 / 暂停进设置再返回 / 编辑器退出之后，上一轮可能留下半截静态状态
				// （chunked、winBlock、ckReady、meta* 等），boot 会当成坏文件直接返回 null，
				// 于是一路回落到解析 json —— 表现就是「开着 hcc 却按 json 加载」。
				// 文件本身是好的：清掉内存态再读一次即可，不需要重开游戏。
				ChartCache.clear();
				cachedChart = cast ChartCache.boot(cacheKey, cacheLabel);
			}
			if (cachedChart != null)
			{
				if(jsonInput != 'events' && ClientPrefs.data.stageFromJson) applyStage(cachedChart, folder, jsonInput);
				ChartCache.stubJson = jsonInput;
				ChartCache.stubFolder = (folder == null) ? '' : folder;
				return cachedChart;
			}
		}

		// ===== 文本直转定长表：v276 起只给超级性能模式用 =====
		// 走表 → generateSong 不建 sectionNotes、不 new Note → 引擎变成纯视觉 + 批量记账。
		// 那正是超级性能模式要的形态，但普通模式靠它就没法玩了：判定、手打、依赖谱面数据的
		// 更要紧的是它没有磁盘缓存、也没经过 .hcc 那套校验，自动把任何谱都转表太冒险。
		// 所以只留给超级性能模式，普通模式一律往下走完整的 Json.parse，
		// 老老实实建 anon 树、老老实实把每一颗 Note 都 new 出来。
		#if sys
		if (ClientPrefs.data.superPerf && !editorLoad && jsonInput != 'events')
		{
			var bigPath:String = null;
			#if MODS_ALLOWED
			var mf:String = Paths.modsJson(Paths.formatToSongPath(folder) + '/' + Paths.formatToSongPath(jsonInput));
			if (FileSystem.exists(mf)) bigPath = mf;
			#end
			if (bigPath == null)
			{
				var pf:String = Paths.json(Paths.formatToSongPath(folder) + '/' + Paths.formatToSongPath(jsonInput));
				if (FileSystem.exists(pf)) bigPath = pf;
			}
			if (bigPath != null)
			{
				var fsz:Float = 0;
				try fsz = FileSystem.stat(bigPath).size catch (e:Dynamic) {}
				var bigRaw:String = File.getContent(bigPath);
				var streamed:Dynamic = ChartCache.loadFromJsonString(cacheKey, bigRaw);
				bigRaw = null;
				if (streamed != null)
				{
					if (ClientPrefs.data.stageFromJson) applyStage(streamed, folder, jsonInput);
					ChartCache.stubJson = jsonInput;
					ChartCache.stubFolder = (folder == null) ? '' : folder;
					trace('[Song] superPerf json -> table (' + Std.int(fsz / 1024) + 'KB)');
					return cast streamed;
				}
			}
		}
		#end

		var rawJson = null;
		
		var formattedFolder:String = Paths.formatToSongPath(folder);
		var formattedSong:String = Paths.formatToSongPath(jsonInput);
		#if MODS_ALLOWED
		var moddyFile:String = Paths.modsJson(formattedFolder + '/' + formattedSong);
		if(FileSystem.exists(moddyFile)) {
			rawJson = File.getContent(moddyFile).trim();
		}
		#end

		if(rawJson == null) {
			var path:String = Paths.json(formattedFolder + '/' + formattedSong);

			#if sys
			if(FileSystem.exists(path))
				rawJson = File.getContent(path).trim();
			else
			#end
				rawJson = Assets.getText(Paths.json(formattedFolder + '/' + formattedSong)).trim();
		}

		while (!rawJson.endsWith("}"))
		{
			rawJson = rawJson.substr(0, rawJson.length - 1);
			// LOL GOING THROUGH THE BULLSHIT TO CLEAN IDK WHATS STRANGE
		}

		// FIX THE CASTING ON WINDOWS/NATIVE
		// Windows???
		// trace(songData);

		// trace('LOADED FROM JSON: ' + songData.notes);
		/* 
			for (i in 0...songData.notes.length)
			{
				trace('LOADED FROM JSON: ' + songData.notes[i].sectionNotes);
				// songData.notes[i].sectionNotes = songData.notes[i].sectionNotes
			}

				daNotes = songData.notes;
				daSong = songData.song;
				daBpm = songData.bpm; */

		var songJson:Dynamic = parseJSONshit(rawJson);
		if(jsonInput != 'events' && ClientPrefs.data.stageFromJson) applyStage(songJson, folder, jsonInput);
		onLoadJson(songJson);
		if (!editorLoad && jsonInput != 'events' && ClientPrefs.data.cacheCharts)
		{
			var writeLabel:String = cacheLabel.length > 0 ? cacheLabel : 'auto';
			ChartCache.saveFrom(cacheKey, songJson, writeLabel);

			// 转换完立刻改用二进制表：首次进谱也走懒实例化，不再为每个 note 建 FlxSprite
			var freshChart:SwagSong = cast ChartCache.boot(cacheKey, writeLabel);
			if (freshChart != null)
			{
				ChartCache.stubJson = jsonInput;
				ChartCache.stubFolder = (folder == null) ? '' : folder;
				songJson = null;
				if (ClientPrefs.data.stageFromJson) applyStage(freshChart, folder, jsonInput);
				return freshChart;
			}
		}
		return songJson;
	}

	public static function parseJSONshit(rawJson:String):SwagSong
	{
		return cast Json.parse(rawJson).song;
	}

	/** v197：当前是否在谱面编辑器里。按类名判断，避免 backend 反向依赖 states 造成循环 import。 */
	public static function inChartEditor():Bool
	{
		var st = FlxG.state;
		if (st == null) return false;
		var cn:String = Type.getClassName(Type.getClass(st));
		return cn != null && cn.indexOf('ChartingState') >= 0;
	}

	// ===== v195：修「开了 stageFromJson 还是黑舞台」 =====

	/** 把 stage 数据喂给 StageData，并做两处兜底：
	 *  1) 缓存/hcc 里的 stage 为空或被兜底成 'stage' 时，直接扫谱面 json 文本把真正的 stage 捞出来
	 *     （流式扫描，最多前 64MB，命中即停，不会把几十 GB 的谱面整个读进内存）；
	 *  2) stage json 里 directory 不是原版关卡库时，强制回退 shared —— 否则 mod 的图片全会被
	 *     Paths 拼成 week_assets/<dir>/... 而找不到，表现就是舞台纯黑。 */
	static function applyStage(chart:Dynamic, folder:String, jsonInput:String):Void
	{
		if (chart == null) return;
		var st:String = null;
		try st = cast chart.stage catch (e:Dynamic) {}
		if (st == null || st.length < 1 || st == 'stage')
		{
			var scan:String = scanStageInFile(folder, jsonInput);
			if (scan != null && scan.length > 0 && scan != 'stage')
			{
				try chart.stage = scan catch (e:Dynamic) {}
				st = scan;
			}
		}
		StageData.loadDirectory(chart);
		StageData.forceNextDirectory = safeLevelDir(StageData.forceNextDirectory);
		trace('[Stage] stage=' + st + ' levelDir=' + StageData.forceNextDirectory);
	}

	/** 只有原版关卡才有对应的 week_assets 库；其余一律 shared，避免 mod 资源被拼错路径。 */
	static function safeLevelDir(dir:String):String
	{
		if (dir == null || dir.length < 1) return dir;
		switch (dir.toLowerCase())
		{
			case 'stage' | 'spooky' | 'philly' | 'limo' | 'mall' | 'mallevil' | 'school' | 'schoolevil' | 'tank'
				| 'week1' | 'week2' | 'week3' | 'week4' | 'week5' | 'week6' | 'week7':
				return dir;
		}
		trace('[Stage] level dir "' + dir + '" 没有对应资源库，回退 shared');
		return '';
	}

	/** 在谱面 json 文件里流式找 "stage": "xxx"，最多扫 limit 字节。 */
	static function scanStageInFile(folder:String, jsonInput:String):String
	{
		var found:String = null;
		#if sys
		var path:String = null;
		#if MODS_ALLOWED
		var mf:String = Paths.modsJson(Paths.formatToSongPath(folder) + '/' + Paths.formatToSongPath(jsonInput));
		if (FileSystem.exists(mf)) path = mf;
		#end
		if (path == null)
		{
			var pf:String = Paths.json(Paths.formatToSongPath(folder) + '/' + Paths.formatToSongPath(jsonInput));
			if (FileSystem.exists(pf)) path = pf;
		}
		if (path == null) return null;

		try
		{
			var fin = File.read(path, true);
			var chunkSize:Int = 1048576;
			var buf:Bytes = Bytes.alloc(chunkSize);
			var carry:String = '';
			var scanned:Int = 0;
			var limit:Int = 67108864;
			while (scanned < limit)
			{
				var n:Int = fin.readBytes(buf, 0, chunkSize);
				if (n <= 0) break;
				scanned += n;
				var str:String = carry + buf.getString(0, n);
				found = findStageInText(str);
				if (found != null) break;
				carry = (str.length > 64) ? str.substr(str.length - 64) : str;
			}
			fin.close();
		}
		catch (e:Dynamic) { trace('[Stage] scan failed: ' + e); }
		#end
		return found;
	}

	static function findStageInText(s:String):String
	{
		var key:String = '"stage"';
		var len:Int = s.length;
		var i:Int = s.indexOf(key, 0);
		while (i >= 0)
		{
			var j:Int = i + key.length;
			while (j < len && isSpaceChar(s, j)) j++;
			if (j < len && s.charAt(j) == ':')
			{
				j++;
				while (j < len && isSpaceChar(s, j)) j++;
				if (j < len && s.charAt(j) == '"')
				{
					var k:Int = s.indexOf('"', j + 1);
					if (k > j) return s.substring(j + 1, k);
				}
				return null;
			}
			i = s.indexOf(key, j);
		}
		return null;
	}

	inline static function isSpaceChar(s:String, i:Int):Bool
	{
		var c:Int = s.charCodeAt(i);
		return c == 32 || c == 9 || c == 10 || c == 13;
	}
}
