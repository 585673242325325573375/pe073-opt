package backend;

import haxe.format.JsonParser;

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

	public static var psychV1Chart:Bool = false;

	private static function onLoadJson(songJson:Dynamic) // Convert old charts to newest format
	{
		// [修复] notes 为空时直接返回，避免在这里 NPE 把整个加载流程打断
		if (songJson == null || songJson.notes == null)
		{
			Diag.log('onLoadJson: 谱面 notes 为 null，跳过转换');
			return;
		}

		if(songJson.events == null)
		{
			songJson.events = [];
			for (secNum in 0...songJson.notes.length)
			{
				var sec:SwagSection = songJson.notes[secNum];
				if (sec == null || sec.sectionNotes == null) continue;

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
		
		//processes the chart if it's made in psych 1.0
		if (psychV1Chart) {
			var curBPM:Float = Conductor.bpm;
			var susDiff = 7500 / curBPM;
			var sectionsData:Array<SwagSection> = songJson.notes;
			if(sectionsData == null) return;

			for (section in sectionsData)
			{
				if (section.changeBPM) {
					curBPM = section.bpm;
					susDiff = 7500 / curBPM;
				}
				var beats:Null<Float> = cast section.sectionBeats;
				if (beats == null || Math.isNaN(beats))
				{
					section.sectionBeats = 4;
					if(Reflect.hasField(section, 'lengthInSteps')) Reflect.deleteField(section, 'lengthInSteps');
				}

				for (note in section.sectionNotes)
				{
					var gottaHitNote:Bool = (note[1] < 4) ? section.mustHitSection : !section.mustHitSection;
					note[1] = (note[1] % 4) + (gottaHitNote ? 0 : 4);

					//i'll figure out this part later but its because Psych 1.0 is weird with sustain lengths
					if (note[2] > 0) {
						note[2] -= susDiff;
						note[2] = Math.fround(note[2] / susDiff) * susDiff;
						note[2] = Math.max(note[2], 0);
					}

					if(!Std.isOfType(note[3], String)) note[3] = editors.ChartingState.noteTypeList[note[3]]; //Backward compatibility + compatibility with Week 7 charts

					if(Std.isOfType(note[3], Bool)) note[3] = (note[3] || section.altAnim ? 'Alt Animation' : ''); //Compatibility with charts made by SNIFF
				}
			}
		}
	}

	public static function hasDifficulty(songName:String, difficulty:String):Bool
	{
		var formattedSong:String = Paths.formatToSongPath(songName);
		var formDiff:String = Paths.formatToSongPath(difficulty);
		var jsonToFind:String = Paths.json(formattedSong + '/' + formattedSong + '-' + formDiff);
		#if MODS_ALLOWED
			if (!CoolUtil.defaultSongs.contains(formattedSong) && !CoolUtil.defaultSongsFormatted.contains(formattedSong))
				jsonToFind = Paths.modsJson(formattedSong + '/' + formattedSong + '-' + formDiff); #end
		if(FileSystem.exists(jsonToFind)) return true;

		return false;
	}
	public static var loadedSongName:String;
	public static function loadFromJson(jsonInput:String, ?folder:String):SwagSong
	{
		if(folder == null) folder = jsonInput;
		var rawJson:String = null;
		
		loadedSongName = folder;

		var formattedFolder:String = Paths.formatToSongPath(folder);
		var formattedSong:String = Paths.formatToSongPath(jsonInput);
		#if MODS_ALLOWED
		var moddyFile:String = Paths.modsJson('$formattedFolder/$formattedSong');
		if(FileSystem.exists(moddyFile)) {
			rawJson = File.getContent(moddyFile).trim();
		}
		#end

		if(rawJson == null) {
			var path:String = Paths.json('$formattedFolder/$formattedSong');
			#if sys
			if(FileSystem.exists(path))
				rawJson = File.getContent(path);
			else
			#end
				rawJson = Assets.getText(path);
		}

		var songJson:Dynamic = parseJSON(rawJson);
		// [修复] 统一展开：无论哪条解析路径，最终拿到的对象顶层必须有 notes，
		// 否则 generateSong 会读到 notes=null，表现就是"进歌后没有箭头也没有音符"。
		songJson = unwrapChart(songJson);
		if(jsonInput != 'events') StageData.loadDirectory(songJson);
		onLoadJson(songJson);

		Diag.log('loadFromJson: ' + jsonInput + '/' + folder
			+ ' | notes=' + (songJson != null && Reflect.hasField(songJson, 'notes') && songJson.notes != null ? songJson.notes.length : -1)
			+ ' | bpm=' + (songJson != null && Reflect.hasField(songJson, 'bpm') ? songJson.bpm : 'null')
			+ ' | rawLen=' + (rawJson != null ? rawJson.length : -1));
		return songJson;
	}

	/**
	 * 把各种包裹形态的谱面统一展开成顶层结构。
	 * 兼容：{"song": {...}}、{"format":"psych_v1", "song": {...}}、已展开的 {...}
	 */
	public static function unwrapChart(obj:Dynamic):Dynamic {
		if (obj == null) return null;

		var hasNotes:Bool = Reflect.hasField(obj, 'notes') && Reflect.field(obj, 'notes') != null;
		if (hasNotes) return obj;

		// 往下钻一层 song（psych v1 / 0.7.3 都是这个包裹）
		if (Reflect.hasField(obj, 'song')) {
			var inner:Dynamic = Reflect.field(obj, 'song');
			if (inner != null && Std.isOfType(inner, String) == false && Reflect.hasField(inner, 'notes'))
				return inner;
		}
		return obj;
	}

	public static function parseJSON(rawJson:String):Dynamic {
		var songJson = cast Json.parse(rawJson);
		psychV1Chart = songJson != null && Reflect.hasField(songJson, 'format');
		if (psychV1Chart) {
			Reflect.deleteField(songJson, 'format');
			// psych v1 的数据在 song 下，必须展开（原版这里直接返回外层，会导致 notes/bpm 全为 null）
			return unwrapChart(songJson);
		}
		return unwrapChart(songJson);
	}
}
