package objects;

import backend.animation.PsychAnimationController;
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
		// v326：多 K 不再无条件关着色器 —— 方向列要跟着 4K 着色，chip 列单独关（见 spForceNoShader）
		if (ClientPrefs.data.noteNoShader && rgbShader != null && rgbShader.enabled)
			rgbShader.enabled = false;
	}

	/** 强制关掉这颗箭头的 RGB 着色器（chip 列图集自带颜色，不需要着色） */
	public function spForceNoShader():Void
	{
		if (rgbShader != null && rgbShader.enabled) rgbShader.enabled = false;
	}

	public function defaultRGB()
	{
		// v337：EK 图集 —— r=主色 / g=白高光 / b=描边，按列的音符索引取
		if (MultiK.ekOn())
		{
			var eIdx:Int = MultiK.ekIdx(Std.int(Math.abs(noteData)));
			rgbShader.r = MultiK.ekInner(eIdx);
			rgbShader.g = 0xFFFFFFFF;
			rgbShader.b = MultiK.ekOutline(eIdx);
			spApplyNoShader();        // 只受玩家「无着色器渲染」影响
			color = 0xFFFFFFFF;
			return;
		}

		// v336：chip 列的灰由着色器算（遮罩三通道和为 1 → R=G=B 即纯灰），不再挂烤好的灰图
		if (MultiK.on() && !isSustainNote && MultiK.isChipLane(Std.int(Math.abs(noteData))) && MultiK.useShader())
		{
			var gCol:Int = MultiK.chipGrayColor();
			rgbShader.r = gCol;
			rgbShader.g = gCol;
			rgbShader.b = gCol;
			spApplyNoShader();       // 只在玩家主动开「无着色器渲染」时才会关
			color = 0xFFFFFFFF;
			return;
		}

		var cIdx:Int = MultiK.colorIdx(Std.int(Math.abs(noteData)));   // v330：多 K 按列方向取色
		var arr:Array<FlxColor> = ClientPrefs.data.arrowRGB[cIdx];
		if(PlayState.isPixelStage) arr = ClientPrefs.data.arrowRGBPixel[cIdx];

		if (arr != null && arr.length >= 3)   // v334：多 K 的列号可能 >4，别再用 noteData <= arr.length 拦掉
		{
			rgbShader.r = arr[0];
			rgbShader.g = arr[1];
			rgbShader.b = arr[2];
		}
		spApplyNoShader();
		if (MultiK.on() && MultiK.isChipLane(Std.int(Math.abs(noteData)))) spForceNoShader();   // v329：下落 Note 的 chip 是灰图，不进着色
		applyLetterTint();
	}

	/** v325：EK 白底字母图集 + 无着色器时，用顶点色逐列上色（颜色 = 原版 arrowRGB 主色，按列方向选）。
	 *  没挂 -mk 图集时把颜色还原成白色，避免污染 chip 那套自带色的贴图。 */
	public function applyLetterTint():Void
	{
		// v326：只有 ≥10K 且无着色器时才用顶点色分列；≤9K 一律原色
		if (MultiK.on() && !PlayState.isPixelStage) color = MultiK.laneTint(Std.int(Math.abs(noteData)));
		else color = 0xFFFFFFFF;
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
			var chipGrayNote:Bool = MultiK.on() && !isSustainNote && MultiK.isChipLane(Std.int(Math.abs(noteData))) && MultiK.useShader();
			// v337：EK 模式所有列（含长条）都吃 EK 的 18 组配色，按音符索引取
			rgbShader = new RGBShaderReference(this, MultiK.ekOn()
				? initializeEkShader(MultiK.ekIdx(Std.int(Math.abs(noteData))))
				: (chipGrayNote ? initializeChipGrayShader(noteData) : initializeGlobalRGBShader(noteData)));
			if(PlayState.SONG != null && PlayState.SONG.disableNoteRGB) rgbShader.enabled = false;   // v334：多 K 不再整体关着色器（否则方向列退化成 R/G/B 遮罩，4K 也错色）

			x += swagWidth * (noteData);
			if(!isSustainNote && (noteData < colArray.length || MultiK.on())) { //Doing this 'if' check to fix the warnings on Senpai songs
				var animToPlay:String = '';
				animToPlay = colAnim;
				animation.play(animToPlay + 'Scroll');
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

			animation.play(colAnim + 'holdend');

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

	/** v336：chip 灰用**独立**的一档调色板。
	 *  按列号共享的那套（globalRgbShaders）里，同列的接键也吃它，Note 一写灰接键就跟着灰；
	 *  所以 chip 灰单独开一组，接键照旧拿原色。 */
	public static var chipGrayShaders:Array<RGBPalette> = [];

	/** v337：EK 图集的调色板，按**音符索引 0–17** 一份（r=主色 / g=白色高光 / b=描边）。 */
	public static var ekShaders:Array<RGBPalette> = [];

	public static function initializeEkShader(idx:Int)
	{
		var i:Int = idx % 18;
		if (i < 0) i += 18;
		if (ekShaders[i] == null)
		{
			var p:RGBPalette = new RGBPalette();
			p.r = MultiK.ekInner(i);
			p.g = 0xFFFFFFFF;
			p.b = MultiK.ekOutline(i);
			ekShaders[i] = p;
		}
		return ekShaders[i];
	}

	public static function initializeChipGrayShader(lane:Int)
	{
		if (chipGrayShaders[lane] == null)
		{
			var p:RGBPalette = new RGBPalette();
			var g:Int = MultiK.chipGrayColor();
			p.r = g;
			p.g = g;
			p.b = g;
			chipGrayShaders[lane] = p;
		}
		return chipGrayShaders[lane];
	}

	public static function initializeGlobalRGBShader(noteData:Int)
	{
		if(globalRgbShaders[noteData] == null)
		{
			var newRGB:RGBPalette = new RGBPalette();
			globalRgbShaders[noteData] = newRGB;

			var cIdx:Int = MultiK.colorIdx(Std.int(Math.abs(noteData)));   // v334：调色板也按列方向取（原来 %4，多 K ≥5K 与帧不同源）
			var arr:Array<FlxColor> = (!PlayState.isPixelStage) ? ClientPrefs.data.arrowRGB[cIdx] : ClientPrefs.data.arrowRGBPixel[cIdx];
			if (arr != null && arr.length >= 3)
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

		// v337：EK 模式一律挂 EK 图集（含 rombus / circle，长条也用它的 hold piece / hold end）
		if (MultiK.ekOn())
		{
			var ekSkin:String = 'noteSkins/' + MultiK.EK_SKIN;
			var ekFile:String = (PlayState.isPixelStage ? 'pixelUI/' : '') + ekSkin + '.png';
			if (Paths.fileExists('images/' + ekFile, IMAGE)) skin = ekSkin;
		}

		// v326：chip 列（无方向的居中列）的箭头头部改挂 chip 图集；长条/尾段仍用材质包
		if (MultiK.on() && MultiK.ekOn() == false && !isSustainNote && MultiK.isChipLane(Std.int(Math.abs(noteData))))
		{
			// v336：着色器模式挂**原遮罩** chip（灰靠渲染算出来）；玩家开了「无着色器渲染」才退烤好的灰图
			var pix:String = (PlayState.isPixelStage ? 'pixelUI/' : '');
			var graySkin:String = defaultNoteSkin + '-' + MultiK.CHIP_GRAY_SKIN;
			var plainSkin:String = defaultNoteSkin + '-' + MultiK.CHIP_SKIN;
			if (MultiK.useShader())
			{
				if (Paths.fileExists('images/' + pix + plainSkin + '.png', IMAGE)) skin = plainSkin;
			}
			else
			{
				if (Paths.fileExists('images/' + pix + graySkin + '.png', IMAGE)) skin = graySkin;
				else if (Paths.fileExists('images/' + pix + plainSkin + '.png', IMAGE)) skin = plainSkin;
			}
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
			frames = Paths.getSparrowAtlas(skin);
			loadNoteAnims();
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
		applyLetterTint();
	}

	public static function getNoteSkinPostfix()
	{
		// v319：多 K 强制 chip（对应 images/NOTE_assets-chip.png）
		// v322：5–9K 若存在 images/NOTE_assets-mk.png（EK 式 A–J 字母图集）优先用它
		if (MultiK.on()) return MultiK.skinPostfix();
		var skin:String = '';
		if(ClientPrefs.data.noteSkin != ClientPrefs.defaultData.noteSkin)
			skin = '-' + ClientPrefs.data.noteSkin.trim().toLowerCase().replace(' ', '_');
		return skin;
	}

	function loadNoteAnims() {
		// v319：多 K 的列可能超过 4（chip 皮肤按颜色命名帧），皮肤里没有这一列的颜色就退回 4 色命名
		// v330：多 K 的图形/帧名跟着列方向（LANE_DIR）走，不再用列号取模，否则方向和颜色会错位
		var _lane:Int = Std.int(Math.abs(noteData));
		var colName:String = MultiK.ekOn()
			? MultiK.ekShape(MultiK.ekIdx(_lane))
			: colArray[MultiK.on() ? MultiK.colorIdx(_lane) : (_lane % colArray.length)];
		var colSafe:String = MultiK.ekOn() ? colName : colArray[MultiK.colorIdx(_lane) % 4];
		colAnim = colName;

		// v326：EK 字母图集那套已作废，帧名一律按 <颜色>0 / <颜色> hold piece 走
		{
			if (isSustainNote)
			{
				attemptToAddAnimationByPrefix('purpleholdend', 'pruple end hold', 24, true); // 旧皮肤里拼错的紫色尾段
				if (!attemptToAddAnimationByPrefix(colAnim + 'holdend', colAnim + ' hold end', 24, true)
					|| !attemptToAddAnimationByPrefix(colAnim + 'hold', colAnim + ' hold piece', 24, true))
				{
					colAnim = colSafe;
					attemptToAddAnimationByPrefix(colAnim + 'holdend', colAnim + ' hold end', 24, true);
					attemptToAddAnimationByPrefix(colAnim + 'hold', colAnim + ' hold piece', 24, true);
				}
			}
			else if (!attemptToAddAnimationByPrefix(colAnim + 'Scroll', colAnim + '0'))
			{
				colAnim = colSafe;
				attemptToAddAnimationByPrefix(colAnim + 'Scroll', colAnim + '0');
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
				y -= (frameHeight * scale.y) - (MultiK.noteW() / 2);
			}
		}
	}

	public function clipToStrumNote(myStrum:StrumNote)
	{
		var center:Float = myStrum.y + offsetY + MultiK.noteW() / 2;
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