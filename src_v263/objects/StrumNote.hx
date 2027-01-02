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
		
		var cIdx:Int = MultiK.colorIdx(Std.int(Math.abs(leData)));   // v330：多 K 按列方向取色
		var arr:Array<FlxColor> = ClientPrefs.data.arrowRGB[cIdx];
		if(PlayState.isPixelStage) arr = ClientPrefs.data.arrowRGBPixel[cIdx];

		// v337：EK 模式接键颜色走 EK 那 18 组（r=主色 / g=白 / b=描边）
		if (MultiK.ekOn())
		{
			var eIdx:Int = MultiK.ekIdx(Std.int(Math.abs(leData)));
			rgbShader = new RGBShaderReference(this, Note.initializeEkShader(eIdx));
			rgbShader.enabled = false;
			@:bypassAccessor
			{
				rgbShader.r = MultiK.ekInner(eIdx);
				rgbShader.g = 0xFFFFFFFF;
				rgbShader.b = MultiK.ekOutline(eIdx);
			}
		}
		else if(arr != null && arr.length >= 3)   // v334：列号 >4 也要取到颜色
		{
			@:bypassAccessor
			{
				rgbShader.r = arr[0];
				rgbShader.g = arr[1];
				rgbShader.b = arr[2];
			}
		}

		noteData = leData;
		this.player = player;
		this.noteData = leData;
		super(x, y);

		var skin:String = null;
		// v337：EK 模式强制 EK 图集（arrowROMBUS / arrowCIRCLE 就在里）
		if(MultiK.ekOn()) skin = 'noteSkins/' + MultiK.EK_SKIN;
		// v319：多 K 强制 chip 材质 —— 谱面自带 arrowSkin 也不认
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
			// v326：chip 列（无方向列）的箭头头部改挂 chip 图集（着色器开 → 灰版）
			var tex:String = texture;
			if (MultiK.ekOn() && Paths.fileExists('images/noteSkins/' + MultiK.EK_SKIN + '.png', IMAGE))
				tex = 'noteSkins/' + MultiK.EK_SKIN;                    // v337：接键也挂 EK 图集
			else if (MultiK.on() && MultiK.isChipLane(Std.int(Math.abs(noteData))))
			{
				var cs:String = Note.defaultNoteSkin + MultiK.chipStrumPostfix();
				if (Paths.fileExists('images/' + cs + '.png', IMAGE)) tex = cs;
			}
			frames = Paths.getSparrowAtlas(tex);
			animation.addByPrefix('green', 'arrowUP');
			animation.addByPrefix('blue', 'arrowDOWN');
			animation.addByPrefix('purple', 'arrowLEFT');
			animation.addByPrefix('red', 'arrowRIGHT');

			antialiasing = ClientPrefs.data.antialiasing;
			setGraphicSize(Std.int(width * 0.7 * MultiK.arrowScale()));   // v319：多 K 按 4/n 缩，n 列刚好占满原 4 列宽度

			// v319：多 K 的列可能超过 4。帧名优先按颜色（chip 皮肤那套 purple/blue/green/red/
			// yellow/violet/darkred/dark/white），皮肤里没有就退回原版方向名（left/down/up/right）。
			var colIdx:Int = MultiK.on() ? MultiK.colorIdx(Std.int(Math.abs(noteData))) : (Std.int(Math.abs(noteData)) % Note.colArray.length);
			var colName:String = Note.colArray[colIdx];
			var colSafe:String = Note.colArray[colIdx % 4];
			var dirNames:Array<String> = ['LEFT', 'DOWN', 'UP', 'RIGHT'];
			var dirName:String = MultiK.on() ? MultiK.strumName(Std.int(Math.abs(noteData))) : dirNames[Std.int(Math.abs(noteData)) % 4];
			var dirSafe:String = dirName;
			// v337：EK 的接键帧名 = arrow + LEFT|DOWN|UP|RIGHT|ROMBUS|CIRCLE，动画帧 = left|down|up|right|rombus|circle + press/confirm
			var ekAnimName:String = '';
			if (MultiK.ekOn())
			{
				var eIdx:Int = MultiK.ekIdx(Std.int(Math.abs(noteData)));
				dirName = MultiK.ekStrum(eIdx);
				dirSafe = dirName;
				ekAnimName = MultiK.ekAnim(eIdx);
			}

			// v326：EK 字母那套作废，静态帧走 arrow<方向>，按下/确认走 <颜色>/<方向> press|confirm
			{
				if (!tryAddAnim('static', 'arrow' + dirName)
					&& !tryAddAnim('static', colName + '0')
					&& !tryAddAnim('static', colSafe + '0'))
					tryAddAnim('static', 'arrow' + dirSafe);

				if (ekAnimName.length > 0)
				{
					tryAddAnim('pressed', ekAnimName + ' press', 24);
					tryAddAnim('confirm', ekAnimName + ' confirm', 24);
				}
				else
				{
					if (!tryAddAnim('pressed', colName + ' press', 24) && !tryAddAnim('pressed', colSafe + ' press', 24))
						tryAddAnim('pressed', dirSafe.toLowerCase() + ' press', 24);
					if (!tryAddAnim('confirm', colName + ' confirm', 24) && !tryAddAnim('confirm', colSafe + ' confirm', 24))
						tryAddAnim('confirm', dirSafe.toLowerCase() + ' confirm', 24);
				}
			}
		}
		updateHitbox();

		if(lastAnim != null)
		{
			playAnim(lastAnim, true);
		}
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

	/** v325：EK 白底字母图集时按列上色（顶点色，无着色器）；没挂 -mk 就还原白色 */
	public function applyLetterTint():Void
	{
		// v326：只有 ≥10K 且无着色器时才用顶点色分列；其余一律原色
		if (MultiK.on() && !PlayState.isPixelStage) color = MultiK.laneTint(Std.int(Math.abs(noteData)));
		else color = 0xFFFFFFFF;
	}

	public function postAddedToGroup() {
		playAnim('static');
		applyLetterTint();
		// v319：多 K 的列距同比压缩（列宽 = swagWidth * 4/n），n 列正好塞满原 4 列那段宽度
		// v322：5–9K 按 EK+ 的列距 = 自身列宽再往里叠 lessX 像素（EK 的 Note.lessX），其余档不叠
		var pitch:Float = MultiK.lanePitch();
		x += pitch * noteData;
		x += MultiK.centerShift();                               // v336：列距统一 4/n 后，居中偏移按实际组宽算（不再吃 EK 的 xtra）
		x += 50;
		x += ((FlxG.width / 2) * player);
		ID = noteData;
	}

	override function update(elapsed:Float) {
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
		if (ClientPrefs.data.noteNoShader) return;
		// v326：chip 列（含 ≥10K 全部列）图集自带颜色，不进着色器；方向列照 4K 走着色
		// v329：接键的 chip 跟普通箭头一样走着色，不灰
		if(useRGBShader) rgbShader.enabled = (animation.curAnim != null && animation.curAnim.name != 'static');
	}

	/** v236：无着色器渲染（打击特效 / 判定按钮层）。
	 *  开关打开时把 rgbShader 整个停掉，owner.shader 回到默认 bitmap shader，
	 *  8 个按钮和所有箭头共用一个贴图状态，不再每帧灌通道参数、不再打断合批。 */
	public function spApplyNoShader():Void
	{
		if (ClientPrefs.data.noteNoShader && rgbShader != null)
			rgbShader.enabled = false;
	}
}
