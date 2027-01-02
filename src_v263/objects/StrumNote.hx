package objects;

import backend.animation.PsychAnimationController;

import shaders.RGBPalette;
import shaders.RGBPalette.RGBShaderReference;

class StrumNote extends FlxSprite
{
	public var rgbShader:RGBShaderReference;
	public var resetAnim:Float = 0;
	private var noteData:Int = 0;
	public var direction:Float = 90;//plan on doing scroll directions soon -bb
	public var downScroll:Bool = false;//plan on doing scroll directions soon -bb
	public var sustainReduce:Bool = true;
	private var player:Int;
	
	public var texture(default, set):String = null;
	private function set_texture(value:String):String {
		if(texture != value) {
			texture = value;
			reloadNote();
		}
		return value;
	}

	public var useRGBShader:Bool = true;
	public function new(x:Float, y:Float, leData:Int, player:Int) {
		animation = new PsychAnimationController(this);

		rgbShader = new RGBShaderReference(this, Note.initializeGlobalRGBShader(leData));
		rgbShader.enabled = false;
		if(PlayState.SONG != null && PlayState.SONG.disableNoteRGB) useRGBShader = false;
		
		// v339：多 K 且不是 4K —— 接键颜色走按列调色板（菱形/chip 灰、EK 额外四色、原版四色）
		if (MultiK.useLanePalette())
		{
			var lIdx:Int = Std.int(Math.abs(leData));
			rgbShader = new RGBShaderReference(this, Note.initializeLaneShader(lIdx));
			rgbShader.enabled = false;
			var rgbL:Array<Int> = MultiK.lanePalette(lIdx);
			// v345：原来用 @:bypassAccessor 写，只改了 RGBShaderReference 自己的字段，
			// 共享调色板（Note.initializeLaneShader 那份）根本没收到颜色 ——
			// 于是这一列的键头要么是默认红/绿/蓝，要么靠同列箭头先出生才被“顺带”刷成对的色。
			// 这里 allowNew=false 直接写 parent（共享调色板），和 Note.defaultRGB 同源。
			rgbShader.allowNew = false;
			@:bypassAccessor
			{
				rgbShader.r = rgbL[0];
				rgbShader.g = rgbL[1];
				rgbShader.b = rgbL[2];
			}
			rgbShader.parent.r = rgbL[0];
			rgbShader.parent.g = rgbL[1];
			rgbShader.parent.b = rgbL[2];
		}
		else
		{
		var cIdx:Int = Std.int(Math.abs(leData)) % 4;   // v319：arrowRGB 只有 4 组，多 K 的列号要取模
		var arr:Array<FlxColor> = ClientPrefs.data.arrowRGB[cIdx];
		if(PlayState.isPixelStage) arr = ClientPrefs.data.arrowRGBPixel[cIdx];
		
		if(leData <= arr.length)
		{
			// v345：同上，颜色要落到共享的全局调色板上，不能只写引用自己
			rgbShader.allowNew = false;
			@:bypassAccessor
			{
				rgbShader.r = arr[0];
				rgbShader.g = arr[1];
				rgbShader.b = arr[2];
			}
			rgbShader.parent.r = arr[0];
			rgbShader.parent.g = arr[1];
			rgbShader.parent.b = arr[2];
		}
		}

		noteData = leData;
		this.player = player;
		this.noteData = leData;
		super(x, y);

		var skin:String = null;
		// v339：菱形列挂 EK 的 rombus 图集；其余列仍走材质包（chip 列在 reloadNote 里单独换）
		if(MultiK.on() && MultiK.isDiamondLane(Std.int(Math.abs(leData))) && Paths.fileExists('images/' + MultiK.diamondSkin() + '.png', IMAGE))
			skin = MultiK.diamondSkin();
		else if(MultiK.on()) skin = Note.defaultNoteSkin;
		else if(PlayState.SONG != null && PlayState.SONG.arrowSkin != null && PlayState.SONG.arrowSkin.length > 1) skin = PlayState.SONG.arrowSkin;
		else skin = Note.defaultNoteSkin;

		var customSkin:String = skin + Note.getNoteSkinPostfix();
		if(Paths.fileExists('images/$customSkin.png', IMAGE)) skin = customSkin;

		texture = skin; //Load texture and anims
		scrollFactor.set();
	}

	public function reloadNote()
	{
		spApplyNoShader();   // v236：换皮重载之后也可能把 shader 装回来
		var lastAnim:String = null;
		if(animation.curAnim != null) lastAnim = animation.curAnim.name;

		if(PlayState.isPixelStage)
		{
			loadGraphic(Paths.image('pixelUI/' + texture));
			width = width / 4;
			height = height / 5;
			loadGraphic(Paths.image('pixelUI/' + texture), true, Math.floor(width), Math.floor(height));

			antialiasing = false;
			setGraphicSize(Std.int(width * PlayState.daPixelZoom * MultiK.arrowScale()));

			animation.add('green', [6]);
			animation.add('red', [7]);
			animation.add('blue', [5]);
			animation.add('purple', [4]);
			switch (Std.int(Math.abs(noteData)) % 4)
			{
				case 0:
					animation.add('static', [0]);
					animation.add('pressed', [4, 8], 12, false);
					animation.add('confirm', [12, 16], 24, false);
				case 1:
					animation.add('static', [1]);
					animation.add('pressed', [5, 9], 12, false);
					animation.add('confirm', [13, 17], 24, false);
				case 2:
					animation.add('static', [2]);
					animation.add('pressed', [6, 10], 12, false);
					animation.add('confirm', [14, 18], 12, false);
				case 3:
					animation.add('static', [3]);
					animation.add('pressed', [7, 11], 12, false);
					animation.add('confirm', [15, 19], 24, false);
			}
		}
		else
		{
			// v339：菱形列挂 EK 图集（arrowROMBUS），chip 列挂 chip 图集（arrowLEFT/DOWN/UP/RIGHT）
			var tex:String = texture;
			if (MultiK.on())
			{
				var laneK:Int = Std.int(Math.abs(noteData));
				if (MultiK.isDiamondLane(laneK))
				{
					if (Paths.fileExists('images/' + MultiK.diamondSkin() + '.png', IMAGE)) tex = MultiK.diamondSkin();
				}
				else if (MultiK.isChipLane(laneK))
				{
					var chipS:String = MultiK.chipSkinForPack();   // v341：优先「当前材质包-chip」
					if (Paths.fileExists('images/' + chipS + '.png', IMAGE)) tex = chipS;
				}
			}
			// v348：同样走安全加载（菱形 EK / chip 皮肤读不到时退默认皮肤，不崩）
			frames = Note.loadAtlasSafe(tex);
			if (frames == null)
			{
				Note.atlasDbg('StrumNote 图集为 null lane=' + noteData + ' tex=' + tex);
				updateHitbox();
				spApplyNoShader();
				return;
			}
			else
			{
				try
				{
					animation.addByPrefix('green', 'arrowUP');
					animation.addByPrefix('blue', 'arrowDOWN');
					animation.addByPrefix('purple', 'arrowLEFT');
					animation.addByPrefix('red', 'arrowRIGHT');
				}
				catch (e:Dynamic) { Note.atlasDbg('StrumNote 注册方向帧失败: ' + e); }
			}

			antialiasing = ClientPrefs.data.antialiasing;
			setGraphicSize(Std.int(width * 0.7 * MultiK.arrowScale()));   // v319：多 K 按 4/n 缩，n 列刚好占满原 4 列宽度

			// v319：多 K 的列可能超过 4。帧名优先按颜色（chip 皮肤那套 purple/blue/green/red/
			// yellow/violet/darkred/dark/white），皮肤里没有就退回原版方向名（left/down/up/right）。
			var colIdx:Int = Std.int(Math.abs(noteData)) % Note.colArray.length;
			var colName:String = Note.colArray[colIdx];
			var colSafe:String = Note.colArray[colIdx % 4];
			var dirNames:Array<String> = ['LEFT', 'DOWN', 'UP', 'RIGHT'];
			var dirSafe:String = MultiK.on() ? MultiK.strumName(Std.int(Math.abs(noteData))) : dirNames[Std.int(Math.abs(noteData)) % 4];
			var dirName:String = dirSafe;
			if (MultiK.isDiamondLane(Std.int(Math.abs(noteData))))   // v339：菱形列的帧名前缀是 rombus
			{
				colName = MultiK.diamondFrame();
				colSafe = colName;
			}

			if (!tryAddAnim('static', 'arrow' + dirName)
				&& !tryAddAnim('static', colName + '0')
				&& !tryAddAnim('static', colSafe + '0'))
				tryAddAnim('static', 'arrow' + dirSafe);

			// v346：整列都没 'static' 帧时，接键会停在图集第 0 帧（白色 arrow 帧）——
			// 兜底用任一存在的 arrow 方向帧，至少不会是一块白。
			if (!animation.exists('static'))
			{
				for (dn in ['LEFT', 'DOWN', 'UP', 'RIGHT'])
					if (tryAddAnim('static', 'arrow' + dn)) break;
			}

			if (!tryAddAnim('pressed', colName + ' press', 24) && !tryAddAnim('pressed', colSafe + ' press', 24))
				tryAddAnim('pressed', dirSafe.toLowerCase() + ' press', 24);
			if (!tryAddAnim('confirm', colName + ' confirm', 24) && !tryAddAnim('confirm', colSafe + ' confirm', 24))
				tryAddAnim('confirm', dirSafe.toLowerCase() + ' confirm', 24);
		}
		updateHitbox();

		if(lastAnim != null)
		{
			playAnim(lastAnim, true);
		}
		spApplyNoShader();   // v345：换图集之后统一再摘一次 shader
	}

	/** v319：只在图集里真有这一组帧时才注册动画（多 K 各列帧名不统一，缺了就往下试） */
	private function tryAddAnim(name:String, prefix:String, frameRate:Float = 24, looped:Bool = false):Bool
	{
		if (animation.exists(name)) return true;
		var found = [];
		@:privateAccess
		animation.findByPrefix(found, prefix);
		if (found.length < 1) return false;
		animation.addByPrefix(name, prefix, frameRate, looped);
		return true;
	}

	public function postAddedToGroup() {
		playAnim('static');
		// v319：多 K 的列距同比压缩（列宽 = swagWidth * 4/n），n 列正好塞满原 4 列那段宽度
		x += Note.swagWidth * MultiK.arrowScale() * noteData;
		x += Note.swagWidth * MultiK.centerShift();   // n<4 时整组往右推，保持居中
		x += 50;
		x += ((FlxG.width / 2) * player);
		ID = noteData;
	}

	override function update(elapsed:Float) {
		// v345：无着色器渲染开着时逐帧兜底（中途切开关、换皮、池化复用都可能装回 shader）
		if (ClientPrefs.data.noteNoShader && shader != null) shader = null;
		if(resetAnim > 0) {
			resetAnim -= elapsed;
			if(resetAnim <= 0) {
				playAnim('static');
				resetAnim = 0;
			}
		}
		super.update(elapsed);
	}

	public function playAnim(anim:String, ?force:Bool = false) {
		animation.play(anim, force);
		if(animation.curAnim != null)
		{
			centerOffsets();
			centerOrigin();
		}
		spApplyNoShader();   // v236：统一收口，先看总开关
		if (ClientPrefs.data.noteNoShader) return;   // v339：多 K 不再强制无着色器（颜色开关就是这一条）
		if(useRGBShader) rgbShader.enabled = (animation.curAnim != null && animation.curAnim.name != 'static');
	}

	/** v236：无着色器渲染（打击特效 / 判定按钮层）。
	 *  开关打开时把 rgbShader 整个停掉，owner.shader 回到默认 bitmap shader，
	 *  8 个按钮和所有箭头共用一个贴图状态，不再每帧灌通道参数、不再打断合批。 */
	public function spApplyNoShader():Void
	{
		if (!ClientPrefs.data.noteNoShader) return;
		// v345：同 Note —— cloneOriginal() 会把 shader 装回 owner 而不改 enabled，
		// 只关标记会漏，这里直接置空 owner.shader，杜绝「某些键头还带着色器」。
		if (rgbShader != null && rgbShader.enabled) rgbShader.enabled = false;
		if (shader != null) shader = null;
	}
}
