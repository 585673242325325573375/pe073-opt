package objects;

import backend.animation.PsychAnimationController;

import shaders.RGBPalette;

import flixel.system.FlxAssets.FlxShader;
import flixel.graphics.frames.FlxFrame;

typedef NoteSplashConfig = {
	anim:String,
	minFps:Int,
	maxFps:Int,
	offsets:Array<Array<Float>>
}

class NoteSplash extends FlxSprite
{
	public var rgbShader:PixelSplashShaderRef;
	private var idleAnim:String;
	private var _textureLoaded:String = null;
	private var _configLoaded:String = null;

	public static var defaultNoteSplash(default, never):String = 'noteSplashes/noteSplashes';
	public static var configs:Map<String, NoteSplashConfig> = new Map<String, NoteSplashConfig>();

	/** v347：喷溅诊断日志（写到 exe 同目录的 splash_debug.txt），前 60 条有效，够定位问题就行 */
	static var dbgLines:Int = 0;
	public static function dbgReset():Void
	{
		#if sys
		dbgLines = 0;
		try
		{
			if (sys.io.FileSystem.exists('splash_debug.txt')) sys.io.File.saveContent('splash_debug.txt', '');
		}
		catch (e:Dynamic) {}
		#end
	}
	public static function dbg(msg:String):Void
	{
		#if sys
		if (dbgLines > 60) return;
		dbgLines++;
		try
		{
			sys.io.File.saveContent('splash_debug.txt',
				(sys.io.FileSystem.exists('splash_debug.txt') ? sys.io.File.getContent('splash_debug.txt') : '')
				+ '[' + Date.now().toString() + '] ' + msg + '\n');
		}
		catch (e:Dynamic) {}
		#end
	}

	/** v236：无着色器渲染（喷溅层）。直接把 shader 摘掉，喷溅回到默认 bitmap shader；
	 *  喷溅的颜色本来是 shader 现算的，摘掉之后走图集原色（图集本身就是彩色的，肉眼看不出差别）。 */
	public function spApplyNoShader():Void
	{
		shader = (ClientPrefs.data.noteNoShader || MultiK.on()) ? null : rgbShader.shader;   // v319：多 K 强制无着色器
	}

	public function new(x:Float = 0, y:Float = 0) {
		super(x, y);

		animation = new PsychAnimationController(this);

		var skin:String = null;
		if(PlayState.SONG.splashSkin != null && PlayState.SONG.splashSkin.length > 0) skin = PlayState.SONG.splashSkin;
		else skin = defaultNoteSplash + getSplashSkinPostfix();
		
		rgbShader = new PixelSplashShaderRef();
		spApplyNoShader();   // v236：喷溅层也归「无着色器渲染」管
		precacheConfig(skin);
		_configLoaded = skin;
		scrollFactor.set();
		//setupNoteSplash(x, y, 0);
	}

	override function destroy()
	{
		configs.clear();
		super.destroy();
	}

	var maxAnims:Int = 2;
	public function setupNoteSplash(x:Float, y:Float, direction:Int = 0, ?note:Note = null) {
		setPosition(x - Note.swagWidth * MultiK.arrowScale() * 0.95, y - Note.swagWidth * MultiK.arrowScale());
		aliveTime = 0;

		var texture:String = null;
		if(note != null && note.noteSplashData.texture != null) texture = note.noteSplashData.texture;
		else if(PlayState.SONG.splashSkin != null && PlayState.SONG.splashSkin.length > 0) texture = PlayState.SONG.splashSkin;
		else texture = defaultNoteSplash + getSplashSkinPostfix();
		
		var config:NoteSplashConfig = null;
		if(_textureLoaded != texture)
			config = loadAnims(texture);
		else
			config = precacheConfig(_configLoaded);

		var tempShader:RGBPalette = null;
		if((note == null || note.noteSplashData.useRGBShader) && (PlayState.SONG == null || !PlayState.SONG.disableNoteRGB))
		{
			// If Note RGB is enabled:
			if(note != null && !note.noteSplashData.useGlobalShader)
			{
				
				if(note.noteSplashData.r != -1) note.rgbShader.r = note.noteSplashData.r;
				if(note.noteSplashData.g != -1) note.rgbShader.g = note.noteSplashData.g;
				if(note.noteSplashData.b != -1) note.rgbShader.b = note.noteSplashData.b;
				tempShader = note.rgbShader.parent;
			}
			else
			{
				// v347：多 K 下 direction 是真实列号（0..n-1），直接拿它索引只有 4 个的
				// globalRgbShaders 会越界（null）—— 喷溅就退回「图集原色、不跟着列上色」。
				// 现在先 %4 再取，越界回落 0，保证每一列喷溅都按方向染色。
				var pdir:Int = direction % 4;
				if (pdir < 0 || pdir >= Note.globalRgbShaders.length) pdir = 0;
				tempShader = Note.globalRgbShaders[pdir];
			}
		}

		alpha = ClientPrefs.data.splashAlpha;
		if(note != null) alpha = note.noteSplashData.a;
		// v347：透明度被存成 0（滑块拖到底 / 老存档）时喷溅和长条特效会「完全不出」，
		// 这里给一个可见下限，保证开关打开就一定看得到东西。
		if (alpha < 0.03) alpha = 0.6;
		rgbShader.copyValues(tempShader);
		// v236：喷溅是池化复用的，shader 只在构造时设一次的话，
		// 开关改动后池里的老实例还会带着染色 shader —— 每次复用都重新判定。
		spApplyNoShader();

		if(note != null) antialiasing = note.noteSplashData.antialiasing;
		if(PlayState.isPixelStage || !ClientPrefs.data.antialiasing) antialiasing = false;

		_textureLoaded = texture;
		offset.set(10, 10);
		// v320：喷溅尺寸跟随 4/n（9K → 44.4%），否则大图集帧会把邻列糊住
		scale.set(MultiK.splashScale());

		direction = Std.int(Math.abs(direction)) % 4;   // v319：喷溅只有 4 个方向帧，多 K 的列取模
		var animNum:Int = FlxG.random.int(1, Std.int(Math.max(1, maxAnims)));
		animation.play('note' + direction + '-' + animNum, true);

		// v347：池化复用 + 皮肤切换后，挑中的那条动画可能压根没注册（maxAnims 变了 / 图集换了），
		// animation.curAnim 就是 null —— 于是这条喷溅永远不画，还会被 update 的兜底 kill 掉。
		// 现在：挑不到就退回该方向第 1 组，再挑不到就把图集重读一遍，最后至少保证有帧可画。
		if (animation.curAnim == null)
		{
			animation.play('note' + direction + '-1', true);
		}
		if (animation.curAnim == null)
		{
			loadAnims(defaultNoteSplash + getSplashSkinPostfix());
			animation.play('note' + direction + '-1', true);
		}
		if (animation.curAnim == null)
			dbg('setup 后仍然没有动画：direction=' + direction + ' maxAnims=' + maxAnims + ' skin=' + texture);

		// v347：出池对象一律复活 —— FlxTypedGroup.recycle 只把 dead 成员递回来，
		// 不 reset / revive 的话 exists 还是 false，整组喷溅一颗都不画（这就是「完全没有打击特效」的根因）。
		revive();
		exists = true;
		visible = true;
		aliveTime = 0;

		var minFps:Int = 22;
		var maxFps:Int = 26;
		if(config != null)
		{
			var animID:Int = direction + ((animNum - 1) * 4);
			//trace('anim: ${animation.curAnim.name}, $animID');
			var offs:Array<Float> = config.offsets[FlxMath.wrap(animID, 0, config.offsets.length-1)];
			offset.x += offs[0];
			offset.y += offs[1];
			minFps = config.minFps;
			maxFps = config.maxFps;
		}
		else
		{
			offset.x += -58;
			offset.y += -55;
		}

		if(animation.curAnim != null)
			animation.curAnim.frameRate = FlxG.random.int(minFps, maxFps);
	}

	public static function getSplashSkinPostfix()
	{
		var skin:String = '';
		if(ClientPrefs.data.splashSkin != ClientPrefs.defaultData.splashSkin)
			skin = '-' + ClientPrefs.data.splashSkin.trim().toLowerCase().replace(' ', '_');
		return skin;
	}

	function loadAnims(skin:String, ?animName:String = null):NoteSplashConfig {
		maxAnims = 0;
		frames = Paths.getSparrowAtlas(skin);
		var config:NoteSplashConfig = null;
		if(frames == null)
		{
			skin = defaultNoteSplash + getSplashSkinPostfix();
			frames = Paths.getSparrowAtlas(skin);
			if(frames == null) //if you really need this, you really fucked something up
			{
				skin = defaultNoteSplash;
				frames = Paths.getSparrowAtlas(skin);
			}
		}
		config = precacheConfig(skin);
		_configLoaded = skin;

		if(animName == null)
			animName = config != null ? config.anim : 'note splash';

		while(true) {
			var animID:Int = maxAnims + 1;
			for (i in 0...4) {   // v319：喷溅皮肤只有 4 个方向
				if (!addAnimAndCheck('note$i-$animID', '$animName ${Note.colArray[i]} $animID', 24, false)) {
					//trace('maxAnims: $maxAnims');
					return config;
				}
			}
			maxAnims++;
			//trace('currently: $maxAnims');
		}
	}

	public static function precacheConfig(skin:String)
	{
		if(configs.exists(skin)) return configs.get(skin);

		var path:String = Paths.getPath('images/$skin.txt', TEXT, true);
		var configFile:Array<String> = CoolUtil.coolTextFile(path);
		if(configFile.length < 1) return null;
		
		var framerates:Array<String> = configFile[1].split(' ');
		var offs:Array<Array<Float>> = [];
		for (i in 2...configFile.length)
		{
			var animOffs:Array<String> = configFile[i].split(' ');
			offs.push([Std.parseFloat(animOffs[0]), Std.parseFloat(animOffs[1])]);
		}

		var config:NoteSplashConfig = {
			anim: configFile[0],
			minFps: Std.parseInt(framerates[0]),
			maxFps: Std.parseInt(framerates[1]),
			offsets: offs
		};
		configs.set(skin, config);
		return config;
	}

	function addAnimAndCheck(name:String, anim:String, ?framerate:Int = 24, ?loop:Bool = false)
	{
		var animFrames = [];
		@:privateAccess
		animation.findByPrefix(animFrames, anim); // adds valid frames to animFrames

		if(animFrames.length < 1) return false;
	
		animation.addByPrefix(name, anim, framerate, loop);
		return true;
	}

	// v347：原来这两行都是 static —— 池里所有喷溅共享一个计时器，而且永不按实例归零。
	// 结果：开局 0.5 秒之后，任何一条「动画没起来」的喷溅在第一次 update 就被 kill 掉，
	// 池子里躺着的全是 dead 对象。改成实例字段，每次 setup 归零。
	var aliveTime:Float = 0;
	var buggedKillTime:Float = 0.5;
	override function update(elapsed:Float) {
		aliveTime += elapsed;
		if((animation.curAnim != null && animation.curAnim.finished) ||
			(animation.curAnim == null && aliveTime >= buggedKillTime)) kill();

		super.update(elapsed);
	}
}

class PixelSplashShaderRef {
	public var shader:PixelSplashShader = new PixelSplashShader();

	public function copyValues(tempShader:RGBPalette)
	{
		var enabled:Bool = false;
		if(tempShader != null)
			enabled = true;

		if(enabled)
		{
			for (i in 0...3)
			{
				shader.r.value[i] = tempShader.shader.r.value[i];
				shader.g.value[i] = tempShader.shader.g.value[i];
				shader.b.value[i] = tempShader.shader.b.value[i];
			}
			shader.mult.value[0] = tempShader.shader.mult.value[0];
		}
		else shader.mult.value[0] = 0.0;
	}

	public function new()
	{
		shader.r.value = [0, 0, 0];
		shader.g.value = [0, 0, 0];
		shader.b.value = [0, 0, 0];
		shader.mult.value = [1];

		var pixel:Float = 1;
		if(PlayState.isPixelStage) pixel = PlayState.daPixelZoom;
		shader.uBlocksize.value = [pixel, pixel];
		//trace('Created shader ' + Conductor.songPosition);
	}
}

class PixelSplashShader extends FlxShader
{
	@:glFragmentHeader('
		#pragma header
		
		uniform vec3 r;
		uniform vec3 g;
		uniform vec3 b;
		uniform float mult;
		uniform vec2 uBlocksize;

		vec4 flixel_texture2DCustom(sampler2D bitmap, vec2 coord) {
			vec2 blocks = openfl_TextureSize / uBlocksize;
			vec4 color = flixel_texture2D(bitmap, floor(coord * blocks) / blocks);
			if (!hasTransform) {
				return color;
			}

			if(color.a == 0.0 || mult == 0.0) {
				return color * openfl_Alphav;
			}

			vec4 newColor = color;
			newColor.rgb = min(color.r * r + color.g * g + color.b * b, vec3(1.0));
			newColor.a = color.a;
			
			color = mix(color, newColor, mult);
			
			if(color.a > 0.0) {
				return vec4(color.rgb, color.a);
			}
			return vec4(0.0, 0.0, 0.0, 0.0);
		}')

	@:glFragmentSource('
		#pragma header

		void main() {
			gl_FragColor = flixel_texture2DCustom(bitmap, openfl_TextureCoordv);
		}')

	public function new()
	{
		super();
	}
}