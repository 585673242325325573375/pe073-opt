package objects;

import backend.animation.PsychAnimationController;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.FlxGraphic;
import openfl.display.BitmapData;
import backend.NoteTypesConfig;

import shaders.RGBPalette;
import shaders.RGBPalette.RGBShaderReference;

import objects.StrumNote;

import flixel.math.FlxRect;

using StringTools;

typedef EventNote = {
	strumTime:Float,
	event:String,
	value1:String,
	value2:String
}

typedef NoteSplashData = {
	disabled:Bool,
	texture:String,
	useGlobalShader:Bool, //breaks r/g/b/a but makes it copy default colors for your custom note
	useRGBShader:Bool,
	antialiasing:Bool,
	r:FlxColor,
	g:FlxColor,
	b:FlxColor,
	a:Float
}

/**
 * The note object used as a data structure to spawn and manage notes during gameplay.
 * 
 * If you want to make a custom note type, you should search for: "function set_noteType"
**/
class Note extends FlxSprite
{
	public var extraData:Map<String, Dynamic> = new Map<String, Dynamic>();

	// ===== v348：图集安全加载（多 K 的菱形/chip 皮肤读不到时不再整谱崩掉）=====
	/** 诊断日志：写到 exe 同目录的 noteSkin_debug.txt，前 40 条 */
	static var atlasLogCount:Int = 0;
	public static function atlasDbg(msg:String):Void
	{
		#if sys
		if (atlasLogCount > 40) return;
		atlasLogCount++;
		try
		{
			sys.io.File.saveContent('noteSkin_debug.txt',
				(sys.FileSystem.exists('noteSkin_debug.txt') ? sys.io.File.getContent('noteSkin_debug.txt') : '')
				+ '[' + Date.now().toString() + '] ' + msg + '\n');
		}
		catch (e:Dynamic) {}
		#end
	}

	/**
	 * v348：任何皮肤图集都走这里加载。
	 * `Paths.getSparrowAtlas(skin)` 一旦 XML 读不到，flixel 的 FlxAtlasFrames.fromSparrow 第 253 行
	 * （`xml.getXml().firstElement()`）会直接 Null Object Reference，整首歌建第一颗音符时就崩 ——
	 * 也就是「1-3K / 5-9K 所有谱面都进不去，4K 和 10K+ 正常」。
	 * 现在：读失败 → 记日志 → 退默认皮肤 → 再失败返回 null，调用点按「没有动画」处理，绝不崩。
	 */
	public static function loadAtlasSafe(key:String):FlxAtlasFrames
	{
		var f:FlxAtlasFrames = null;
		try
		{
			f = Paths.getSparrowAtlas(key);
		}
		catch (e:Dynamic)
		{
			atlasDbg('读不到 ' + key + ' 原因: ' + e);
			f = null;
		}
		// v348：走一次文件直读 —— Psych 的 getSparrowAtlas 把 XML 的**路径字符串**丢给
		// FlxAtlasFrames.fromSparrow，只要这个路径不在 lime 的资产清单里，flixel 会把路径当 XML 内容解析，
		// 得到空文档 → 第 253 行 firstElement() 直接 NPE。这里绕开清单，直接从磁盘读 png + xml。
		#if sys
		if (f == null)
		{
			try
			{
				var pngPath:String = Paths.getPath('images/' + key + '.png', IMAGE);
				var xmlPath:String = Paths.getPath('images/' + key + '.xml', TEXT);
				if (pngPath != null && xmlPath != null && sys.FileSystem.exists(pngPath) && sys.FileSystem.exists(xmlPath))
				{
					var g:FlxGraphic = FlxGraphic.fromBitmapData(BitmapData.fromFile(pngPath), false, key);
					if (g != null) f = FlxAtlasFrames.fromSparrow(g, sys.io.File.getContent(xmlPath));
					if (f != null) atlasDbg('文件直读成功 ' + key);
				}
				else atlasDbg('文件直读找不到文件 ' + key + ' png=' + pngPath + ' xml=' + xmlPath);
			}
			catch (e:Dynamic) { atlasDbg('文件直读失败 ' + key + ' : ' + e); f = null; }
		}
		#end
		if (f == null)
		{
			if (key != defaultNoteSkin)
			{
				try
				{
					f = Paths.getSparrowAtlas(defaultNoteSkin);
					atlasDbg('已退回默认皮肤 ' + defaultNoteSkin + '（原 ' + key + '）');
				}
				catch (e:Dynamic)
				{
					atlasDbg('默认皮肤也读不到: ' + e);
					f = null;
				}
			}
			else atlasDbg('默认皮肤 ' + defaultNoteSkin + ' 读取返回 null');
		}
		return f;
	}

	public var strumTime:Float = 0;
	public var noteData:Int = 0;

	public var mustPress:Bool = false;
	public var canBeHit:Bool = false;
	public var tooLate:Bool = false;

	public var wasGoodHit:Bool = false;
	public var missed:Bool = false;

	public var ignoreNote:Bool = false;
	/** v310：假物量（Change Note Multiplier）给这颗音符的倍率，命中时按这个加物量，默认 1 */
	public var noteMul:Int = 1;
	/** v238：长条段自己那一格的时长（毫秒）。超级性能模式下要按这个把「过线到收回」摊开，而不是到点整段消失。 */
	public var spStepMs:Float = 0;
	/** v259：这条长条段合并了几格（1 = 没合并）。超级性能 + 更好的箭头吞噬时，整条长条只留「一段拉满 + 一段收尾」。 */
	public var spMergedSus:Int = 1;
	public var hitByOpponent:Bool = false;
	public var noteWasHit:Bool = false;
	public var prevNote:Note;
	public var nextNote:Note;

	public var spawned:Bool = false;

	public var tail:Array<Note> = []; // for sustains
	public var parent:Note;
	public var blockHit:Bool = false; // only works for player

	public var sustainLength:Float = 0;
	public var isSustainNote:Bool = false;
	public var noteType(default, set):String = null;

	public var eventName:String = '';
	public var eventLength:Int = 0;
	public var eventVal1:String = '';
	public var eventVal2:String = '';

	public var rgbShader:RGBShaderReference;
	public static var globalRgbShaders:Array<RGBPalette> = [];
	public var inEditor:Bool = false;

	public var animSuffix:String = '';
	/** v319：这颗箭头实际注册的动画列名（多 K 皮肤缺色时退回 4 色名） */
	public var colAnim:String = 'purple';
	public var gfNote:Bool = false;
	public var earlyHitMult:Float = 1;
	public var lateHitMult:Float = 1;
	public var lowPriority:Bool = false;

	public static var SUSTAIN_SIZE:Int = 44;
	public static var swagWidth:Float = 160 * 0.7;
	// v319：多 K 列名（0-3 标准 4K 一套，4-7 第二套，8 = space 白）
	public static var colArray:Array<String> = ['purple', 'blue', 'green', 'red', 'yellow', 'violet', 'darkred', 'dark', 'white'];
	public static var defaultNoteSkin(default, never):String = 'noteSkins/NOTE_assets';

	public var noteSplashData:NoteSplashData = {
		disabled: false,
		texture: null,
		antialiasing: !PlayState.isPixelStage,
		useGlobalShader: false,
		useRGBShader: (PlayState.SONG != null) ? !(PlayState.SONG.disableNoteRGB == true) : true,
		r: -1,
		g: -1,
		b: -1,
		a: ClientPrefs.data.splashAlpha
	};

	public var offsetX:Float = 0;
	public var offsetY:Float = 0;
	public var offsetAngle:Float = 0;
	public var multAlpha:Float = 1;
	public var multSpeed(default, set):Float = 1;

	public var copyX:Bool = true;
	public var copyY:Bool = true;
	public var copyAngle:Bool = true;
	public var copyAlpha:Bool = true;

	public var hitHealth:Float = 0.023;
	public var missHealth:Float = 0.0475;
	public var rating:String = 'unknown';
	public var ratingMod:Float = 0; //9 = unknown, 0.25 = shit, 0.5 = bad, 0.75 = good, 1 = sick
	public var ratingDisabled:Bool = false;

	public var texture(default, set):String = null;

	public var noAnimation:Bool = false;
	public var noMissAnimation:Bool = false;
	public var hitCausesMiss:Bool = false;
	public var distance:Float = 2000; //plan on doing scroll directions soon -bb

	public var hitsoundDisabled:Bool = false;
	public var hitsoundChartEditor:Bool = true;
	public var hitsound:String = 'hitsound';

	private function set_multSpeed(value:Float):Float {
		resizeByRatio(value / multSpeed);
		multSpeed = value;
		//trace('fuck cock');
		return value;
	}

	public function resizeByRatio(ratio:Float) //haha funny twitter shit
	{
		if(isSustainNote && animation.curAnim != null && !animation.curAnim.name.endsWith('end'))
		{
			scale.y *= ratio;
			updateHitbox();
		}
	}

	private function set_texture(value:String):String {
		if(texture != value) reloadNote(value);

		texture = value;
		return value;
	}

	/** v236：无着色器渲染（箭头层）。
	 *  每颗箭头都会挂一个 RGB 染色 shader（RGBShaderReference），绘制前要灌一次通道参数，
	 *  等于每颗一次独立 draw call —— 密集段几千颗就是几千次。
	 *  关掉后 shader 置空，箭头回到默认 bitmap shader，全场景共用一个贴图状态，可以合批。
	 *  注意 set_r/g/b 里有 cloneOriginal() 会把 shader 装回去，所以每次改色之后都要再关一次。 */
	public function spApplyNoShader():Void
	{
		if (!ClientPrefs.data.noteNoShader) return;
		// v345：只关 enabled 不够。RGBShaderReference.set_r/g/b 里的 cloneOriginal() 会把 shader
		// 直接塞回 owner.shader，但不改 enabled 标记 —— 于是「enabled=false 但 shader 还挂着」
		// 的箭头会漏过去，某些列照旧走着色器、另一些列走裸像素，看起来就是颜色渲染错。
		// 这里直接把 owner.shader 置空，双保险。
		if (rgbShader != null && rgbShader.enabled) rgbShader.enabled = false;
		if (shader != null) shader = null;
	}

	public function defaultRGB()
	{
		// v339：多 K 且不是 4K —— 颜色一律按列的调色板（菱形/chip 灰、EK 额外四色、原版四色）
		if (MultiK.useLanePalette())
		{
			var rgbL:Array<Int> = MultiK.lanePalette(Std.int(Math.abs(noteData)));
			rgbShader.r = rgbL[0];
			rgbShader.g = rgbL[1];
			rgbShader.b = rgbL[2];
			spApplyNoShader();
			return;
		}

		var cIdx:Int = Std.int(Math.abs(noteData)) % 4;   // v319：arrowRGB 只有 4 组，多 K 列号要取模
		var arr:Array<FlxColor> = ClientPrefs.data.arrowRGB[cIdx];
		if(PlayState.isPixelStage) arr = ClientPrefs.data.arrowRGBPixel[cIdx];

		if (noteData > -1 && noteData <= arr.length)
		{
			rgbShader.r = arr[0];
			rgbShader.g = arr[1];
			rgbShader.b = arr[2];
		}
		spApplyNoShader();
	}

	private function set_noteType(value:String):String {
		noteSplashData.texture = PlayState.SONG != null ? PlayState.SONG.splashSkin : 'noteSplashes';
		defaultRGB();

		if(noteData > -1 && noteType != value) {
			switch(value) {
				case 'Hurt Note':
					ignoreNote = mustPress;
					//reloadNote('HURTNOTE_assets');
					//this used to change the note texture to HURTNOTE_assets.png,
					//but i've changed it to something more optimized with the implementation of RGBPalette:

					// note colors
					rgbShader.r = 0xFF101010;
					rgbShader.g = 0xFFFF0000;
					rgbShader.b = 0xFF990022;

					// splash data and colors
					noteSplashData.r = 0xFFFF0000;
					noteSplashData.g = 0xFF101010;
					noteSplashData.texture = 'noteSplashes/noteSplashes-electric';

					// gameplay data
					lowPriority = true;
					missHealth = isSustainNote ? 0.25 : 0.1;
					hitCausesMiss = true;
					hitsound = 'cancelMenu';
					hitsoundChartEditor = false;
				case 'Alt Animation':
					animSuffix = '-alt';
				case 'No Animation':
					noAnimation = true;
					noMissAnimation = true;
				case 'GF Sing':
					gfNote = true;
			}
			spApplyNoShader();   // v236：Hurt Note 之类的改色会把 shader 装回来，这里再关一次
			if (value != null && value.length > 1) NoteTypesConfig.applyNoteTypeData(this, value);
			if (hitsound != 'hitsound' && ClientPrefs.data.hitsoundVolume > 0) Paths.sound(hitsound); //precache new sound for being idiot-proof
			noteType = value;
		}
		return value;
	}

	public function new(strumTime:Float, noteData:Int, ?prevNote:Note, ?sustainNote:Bool = false, ?inEditor:Bool = false, ?createdFrom:Dynamic = null)
	{
		super();

		animation = new PsychAnimationController(this);

		antialiasing = ClientPrefs.data.antialiasing;
		if(createdFrom == null) createdFrom = PlayState.instance;

		if (prevNote == null)
			prevNote = this;

		this.prevNote = prevNote;
		isSustainNote = sustainNote;
		this.inEditor = inEditor;
		this.moves = false;

		x += (ClientPrefs.data.middleScroll ? PlayState.STRUM_X_MIDDLESCROLL : PlayState.STRUM_X) + 50;
		// MAKE SURE ITS DEFINITELY OFF SCREEN?
		y -= 2000;
		this.strumTime = strumTime;
		if(!inEditor) this.strumTime += ClientPrefs.data.noteOffset;

		this.noteData = noteData;

		if(noteData > -1) {
			texture = '';
			rgbShader = new RGBShaderReference(this, initializeGlobalRGBShader(noteData));
			if(PlayState.SONG != null && PlayState.SONG.disableNoteRGB) rgbShader.enabled = false;
			// v339：多 K 非 4K 换按列调色板（每列一份，互不污染）
			if (MultiK.useLanePalette()) rgbShader = new RGBShaderReference(this, initializeLaneShader(Std.int(Math.abs(noteData))));

			x += swagWidth * (noteData);
			// v346：原来是 noteData < colArray.length（=9）才播动画 —— 10K 以上第 10 列起整列
			// 一次都没 play 过，精灵停在图集第 0 帧（那是接键用的白色 arrow 帧），
			// 表现就是「每多一个键位，右端就多一列白色箭头」。
			// 改成按「动画到底注册成功没有」判断：高 K 列只要框架在就照播。
			if(!isSustainNote && animation.exists(colAnim + 'Scroll')) {
				animation.play(colAnim + 'Scroll');
			}
		}

		// trace(prevNote);

		if(prevNote != null)
			prevNote.nextNote = this;

		if (isSustainNote && prevNote != null)
		{
			// v297：长条透明度走百分比设置（默认 0.6，和原版一致；100% 就是实心长条）
			var susA:Float = ClientPrefs.data.sustainAlpha;
			alpha = susA;
			multAlpha = susA;
			hitsoundDisabled = true;
			if(ClientPrefs.data.downScroll) flipY = true;

			offsetX += width / 2;
			copyAngle = false;

			// v346：尾段同理——帧没注册成功就别播，播空的会卡在图集第 0 帧（白色）
			if (animation.exists(colAnim + 'holdend')) animation.play(colAnim + 'holdend');

			updateHitbox();

			offsetX -= width / 2;

			if (PlayState.isPixelStage)
				offsetX += 30;

			if (prevNote.isSustainNote)
			{
				prevNote.animation.play(prevNote.colAnim + 'hold');

				prevNote.scale.y *= Conductor.stepCrochet / 100 * 1.05;
				if(createdFrom != null && createdFrom.songSpeed != null) prevNote.scale.y *= createdFrom.songSpeed;

				if(PlayState.isPixelStage) {
					prevNote.scale.y *= 1.19;
					prevNote.scale.y *= (6 / height); //Auto adjust note size
				}
				prevNote.updateHitbox();
				// prevNote.setGraphicSize();
			}

			if(PlayState.isPixelStage)
			{
				scale.y *= PlayState.daPixelZoom;
				updateHitbox();
			}
			earlyHitMult = 0;
		}
		else if(!isSustainNote)
		{
			centerOffsets();
			centerOrigin();
		}
		x += offsetX;
		spApplyNoShader();   // v236：构造里也可能改过颜色，最后统一关一次
	}

	/** v339：按列三色（菱形/chip 的灰、EK 额外四色、原版四色都走这里） */
	public static var laneShaders:Array<RGBPalette> = [];

	public static function initializeLaneShader(lane:Int):RGBPalette
	{
		var i:Int = lane % MultiK.MAX_LANES;
		if (i < 0) i += MultiK.MAX_LANES;
		if (laneShaders[i] == null)
		{
			var pal:RGBPalette = new RGBPalette();
			var rgb:Array<Int> = MultiK.lanePalette(lane);
			pal.r = rgb[0];
			pal.g = rgb[1];
			pal.b = rgb[2];
			laneShaders[i] = pal;
		}
		return laneShaders[i];
	}

	public static function initializeGlobalRGBShader(noteData:Int)
	{
		if(globalRgbShaders[noteData] == null)
		{
			var newRGB:RGBPalette = new RGBPalette();
			globalRgbShaders[noteData] = newRGB;

			var cIdx:Int = Std.int(Math.abs(noteData)) % 4;
			var arr:Array<FlxColor> = (!PlayState.isPixelStage) ? ClientPrefs.data.arrowRGB[cIdx] : ClientPrefs.data.arrowRGBPixel[cIdx];
			if (noteData > -1 && noteData <= arr.length)
			{
				newRGB.r = arr[0];
				newRGB.g = arr[1];
				newRGB.b = arr[2];
			}
		}
		return globalRgbShaders[noteData];
	}

	var _lastNoteOffX:Float = 0;
	static var _lastValidChecked:String; //optimization
	public var originalHeight:Float = 6;
	public var correctionOffset:Float = 0; //dont mess with this
	public function reloadNote(texture:String = '', postfix:String = '') {
		if(texture == null) texture = '';
		if(postfix == null) postfix = '';

		var skin:String = texture + postfix;
		if(texture.length < 1) {
			skin = (PlayState.SONG != null && !MultiK.on()) ? PlayState.SONG.arrowSkin : null;
			if(skin == null || skin.length < 1)
				skin = defaultNoteSkin + postfix;
		}

		var animName:String = null;
		if(animation.curAnim != null) {
			animName = animation.curAnim.name;
		}

		var skinPixel:String = skin;
		var lastScaleY:Float = scale.y;
		var skinPostfix:String = getNoteSkinPostfix();
		var customSkin:String = skin + skinPostfix;
		var path:String = PlayState.isPixelStage ? 'pixelUI/' : '';
		if(customSkin == _lastValidChecked || Paths.fileExists('images/' + path + customSkin + '.png', IMAGE))
		{
			skin = customSkin;
			_lastValidChecked = customSkin;
		}
		else skinPostfix = '';

		// v339：菱形列挂 EK 的 rombus 图集（含 rombus hold piece / hold end）；
		// chip 列挂 chip 图集（只有箭头头部，长条/尾段仍走材质包的普通长条）
		if (MultiK.on())
		{
			var laneS:Int = Std.int(Math.abs(noteData));
			if (MultiK.isDiamondLane(laneS))
			{
				if (Paths.fileExists('images/' + MultiK.diamondSkin() + '.png', IMAGE)) skin = MultiK.diamondSkin();
			}
			else if (MultiK.isChipLane(laneS) && !isSustainNote)
			{
				// v341：优先「当前材质包-chip」，缺了退默认 NOTE_assets-chip
				var chipS:String = MultiK.chipSkinForPack();
				if (Paths.fileExists('images/' + chipS + '.png', IMAGE)) skin = chipS;
			}
		}

		if(PlayState.isPixelStage) {
			if(isSustainNote) {
				var graphic = Paths.image('pixelUI/' + skinPixel + 'ENDS' + skinPostfix);
				loadGraphic(graphic, true, Math.floor(graphic.width / 4), Math.floor(graphic.height / 2));
				originalHeight = graphic.height / 2;
			} else {
				var graphic = Paths.image('pixelUI/' + skinPixel + skinPostfix);
				loadGraphic(graphic, true, Math.floor(graphic.width / 4), Math.floor(graphic.height / 5));
			}
			setGraphicSize(Std.int(width * PlayState.daPixelZoom * MultiK.arrowScale()));
			loadPixelNoteAnims();
			antialiasing = false;

			if(isSustainNote) {
				offsetX += _lastNoteOffX;
				_lastNoteOffX = (width - 7) * (PlayState.daPixelZoom / 2);
				offsetX -= _lastNoteOffX;
			}
		} else {
			// v348：走安全加载，图集读不到就退默认皮肤，不再让整首歌在建第一颗音符时崩掉
			frames = loadAtlasSafe(skin);
			try
			{
				loadNoteAnims();
			}
			catch (e:Dynamic)
			{
				atlasDbg('loadNoteAnims 失败 skin=' + skin + ' : ' + e);
			}
			if(!isSustainNote)
			{
				centerOffsets();
				centerOrigin();
			}
		}

		if(isSustainNote) {
			scale.y = lastScaleY;
		}
		updateHitbox();

		if(animName != null)
			animation.play(animName, true);

		spApplyNoShader();   // v345：换图集（菱形 / chip / 材质包）之后统一再摘一次 shader
	}

	public static function getNoteSkinPostfix()
	{
		// v341：多 K 的方向列也跟随玩家选的材质包（原来返回空串，换包等于没反应）
		if (MultiK.on()) return MultiK.packName().length > 0 ? '-' + MultiK.packName() : '';
		var skin:String = '';
		if(ClientPrefs.data.noteSkin != ClientPrefs.defaultData.noteSkin)
			skin = '-' + ClientPrefs.data.noteSkin.trim().toLowerCase().replace(' ', '_');
		return skin;
	}

	function loadNoteAnims() {
		// v319：多 K 的列可能超过 4（chip 皮肤按颜色命名帧），皮肤里没有这一列的颜色就退回 4 色命名
		var colName:String = MultiK.on()
			? colArray[MultiK.dirOf(Std.int(Math.abs(noteData))) % 4]
			: colArray[Std.int(Math.abs(noteData)) % colArray.length];
		var colSafe:String = colArray[Std.int(Math.abs(noteData)) % 4];
		if (MultiK.isDiamondLane(Std.int(Math.abs(noteData))))   // v339：菱形列的帧名前缀是 rombus
		{
			colName = MultiK.diamondFrame();
			colSafe = colName;
		}
		colAnim = colName;
		if (isSustainNote)
		{
			attemptToAddAnimationByPrefix('purpleholdend', 'pruple end hold', 24, true); // 旧皮肤里拼错的紫色尾段
			if (!attemptToAddAnimationByPrefix(colAnim + 'holdend', colAnim + ' hold end', 24, true)
				|| !attemptToAddAnimationByPrefix(colAnim + 'hold', colAnim + ' hold piece', 24, true))
			{
				colAnim = colSafe;
				attemptToAddAnimationByPrefix(colAnim + 'holdend', colAnim + ' hold end', 24, true);
				attemptToAddAnimationByPrefix(colAnim + 'hold', colAnim + ' hold piece', 24, true);
				// v346：还是没帧就按 colArray 挨个试，避免长条整段空白/白屏
				if (!animation.exists(colAnim + 'hold'))
				{
					for (cb in colArray)
					{
						if (attemptToAddAnimationByPrefix(cb + 'holdend', cb + ' hold end', 24, true)
							&& attemptToAddAnimationByPrefix(cb + 'hold', cb + ' hold piece', 24, true))
						{
							colAnim = cb;
							break;
						}
					}
				}
			}
		}
		else if (!attemptToAddAnimationByPrefix(colAnim + 'Scroll', colAnim + '0'))
		{
			colAnim = colSafe;
			if (!attemptToAddAnimationByPrefix(colAnim + 'Scroll', colAnim + '0'))
			{
				// v346：连退回 4 色命名都没帧（图集缺这一列）——再按 colArray 挨个试，
				// 只要有一组能注册就用它，绝不让动画空着停在图集第 0 帧（那是白色的接键帧）。
				for (cb in colArray)
				{
					if (attemptToAddAnimationByPrefix(cb + 'Scroll', cb + '0'))
					{
						colAnim = cb;
						break;
					}
				}
			}
		}

		setGraphicSize(Std.int(width * 0.7 * MultiK.arrowScale()));   // v319：多 K 按 4/n 缩
		updateHitbox();
	}

	function loadPixelNoteAnims() {
		var cpx:Int = Std.int(Math.abs(noteData)) % 4;   // v319：像素皮肤只有 4 列
		colAnim = colArray[cpx];
		if(isSustainNote)
		{
			animation.add(colAnim + 'holdend', [cpx + 4], 24, true);
			animation.add(colAnim + 'hold', [cpx], 24, true);
		} else animation.add(colAnim + 'Scroll', [cpx + 4], 24, true);
	}

	function attemptToAddAnimationByPrefix(name:String, prefix:String, framerate:Float = 24, doLoop:Bool = true):Bool
	{
		var animFrames = [];
		@:privateAccess
		animation.findByPrefix(animFrames, prefix); // adds valid frames to animFrames
		if(animFrames.length < 1) return false;

		animation.addByPrefix(name, prefix, framerate, doLoop);
		return true;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		// v345：无着色器渲染开着时，每帧兜底摘一次 —— 池化复用 / 中途切开关 / 换皮重载
		// 都可能把 shader 装回来，逐帧只做一次 null 判断，代价可忽略。
		if (ClientPrefs.data.noteNoShader && shader != null) shader = null;

		if (mustPress)
		{
			canBeHit = (strumTime > Conductor.songPosition - (Conductor.safeZoneOffset * lateHitMult) &&
						strumTime < Conductor.songPosition + (Conductor.safeZoneOffset * earlyHitMult));

			if (strumTime < Conductor.songPosition - Conductor.safeZoneOffset && !wasGoodHit)
				tooLate = true;
		}
		else
		{
			canBeHit = false;

			if (strumTime < Conductor.songPosition + (Conductor.safeZoneOffset * earlyHitMult))
			{
				if((isSustainNote && prevNote.wasGoodHit) || strumTime <= Conductor.songPosition)
					wasGoodHit = true;
			}
		}

		if (tooLate && !inEditor)
		{
			if (alpha > 0.3)
				alpha = 0.3;
		}
	}

	override public function destroy()
	{
		super.destroy();
		_lastValidChecked = '';
	}

	public function followStrumNote(myStrum:StrumNote, fakeCrochet:Float, songSpeed:Float = 1)
	{
		var strumX:Float = myStrum.x;
		var strumY:Float = myStrum.y;
		var strumAngle:Float = myStrum.angle;
		var strumAlpha:Float = myStrum.alpha;
		var strumDirection:Float = myStrum.direction;

		distance = (0.45 * (Conductor.songPosition - strumTime) * songSpeed * multSpeed);
		if (!myStrum.downScroll) distance *= -1;

		var angleDir = strumDirection * Math.PI / 180;
		if (copyAngle)
			angle = strumDirection - 90 + strumAngle + offsetAngle;

		if(copyAlpha)
			alpha = strumAlpha * multAlpha;

		if(copyX)
			x = strumX + offsetX + Math.cos(angleDir) * distance;

		if(copyY)
		{
			y = strumY + offsetY + correctionOffset + Math.sin(angleDir) * distance;
			if(myStrum.downScroll && isSustainNote)
			{
				if(PlayState.isPixelStage)
				{
					y -= PlayState.daPixelZoom * 9.5;
				}
				// v266：合并长条（一张贴图拉满整条）的 y 必须按**整条**高度定位。
				// v259 按单格高度减，整条会整体下沉 (floorSus-1) 格 —— 判定线那边
				// clipToStrumNote 算出的 (center - y) 是错位值，长条只能整块冒出来 / 整块没，
				// 观感就是「一节一节」。按整条定位后 clipRect 随时间连续变化，
				// 判定线像吃东西一样一点点把长条吃掉（普通非长条箭头不受影响，它们走原路径）。
				y -= (frameHeight * scale.y) - (Note.swagWidth * MultiK.arrowScale() / 2);
			}
		}
	}

	public function clipToStrumNote(myStrum:StrumNote)
	{
		var center:Float = myStrum.y + offsetY + Note.swagWidth * MultiK.arrowScale() / 2;
		// v238：超级性能模式 + 更好的箭头吞食时，被判定线吞掉的长条也要走这条裁剪 ——
		// 以前它被排除在外，只能整段整段消失，观感就是一节一节的。
		var spCare:Bool = isSustainNote && ignoreNote && ClientPrefs.data.superPerf;
		if(isSustainNote && (mustPress || !ignoreNote || spCare) &&
			(!mustPress || spCare || (wasGoodHit || (prevNote.wasGoodHit && !canBeHit))))
		{
			var swagRect:FlxRect = clipRect;
			if(swagRect == null) swagRect = new FlxRect(0, 0, frameWidth, frameHeight);

			if (myStrum.downScroll)
			{
				if(y - offset.y * scale.y + height >= center)
				{
					swagRect.width = frameWidth;
					// v269：高度必须夹在 0 以上。长条整体越过判定线后 (center - y) 变负，
					// 负高度会让渲染端把整条又画出来一帧（闪一下），观感就是「一节一节地跳」。
					swagRect.height = Math.max(0, (center - y) / scale.y);
					swagRect.y = frameHeight - swagRect.height;
				}
			}
			else if (y + offset.y * scale.y <= center)
			{
				swagRect.y = (center - y) / scale.y;
				swagRect.width = width / scale.x;
				swagRect.height = Math.max(0, (height / scale.y) - swagRect.y);
			}
			clipRect = swagRect;
		}
	}

	@:noCompletion
	override function set_clipRect(rect:FlxRect):FlxRect
	{
		clipRect = rect;

		if (frames != null)
			frame = frames.frames[animation.frameIndex];

		return rect;
	}
}