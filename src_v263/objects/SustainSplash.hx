package objects;

import shaders.RGBPalette;

/**
 * 更好的长条特效（v279）：JSE 式「长按持续喷溅」。
 *
 * 移植自 JSE 1.51.1 的 play/objects/SustainSplash.hx
 * （那份代码本身来自 Psych Online，credit: NotMagniill / Snirozu）。
 *
 * 与原版的差异（为了能挂在这套引擎上，行为一致、依赖削减）：
 *  - 不挂 RGBPalette 染色 shader，直接走图集原色（与 noteNoShader 的口径一致）
 *  - 生命周期不用 FlxTimer，改成绝对时间戳 holdEndT：
 *      普通模式 = 命中瞬间的 songPosition + 长条剩余时长
 *      超级性能模式 = spHoldEnd[lane]（时间轴上算好的长按截止时间）
 *    这样两种模式共用同一套收尾逻辑，超性下每帧调用不会重置动画。
 *  - 松手判定沿用 JSE（strum 回到 static 就收），但带 300ms 宽限：
 *      自动演奏/botplay 走 strumPlayAnim 会把 resetAnim 设成 0.18 秒，
 *      strum 0.18 秒后自己弹回 static，按 JSE 原始口径会当场把喷溅收掉，
 *      表现就是「开了也看不见」。所以起喷溅后 300ms 内一律不因 static 收尾，
 *      之后仍按 JSE 口径（松手即收）。时间到 holdEndT 同样收。
 *
 * v279 修的两个真问题（这两条是「开了完全看不见」的主因）：
 *  1) 原移植里多加了 offset.set(106.25, 100)。Sparrow 图集的 frameX/frameY 已经由
 *     FlxAtlasFrames 写进每帧的 offset，再叠一层 106/100 会把整张溅射图挪到箭头左上方，
 *     实际画在离箭头很远的地方（甚至跑出可视区）。JSE 原版根本没有这一行，已删。
 *  2) 原移植里多加了 scrollFactor.set()（置 0,0）。JSE 原版没设，走默认 (1,1)。
 *     noteGroup 虽然挂在 camHUD 下，但 camHUD.zoom 会随 Add Camera Zoom 事件变化，
 *     scrollFactor 0 的对象不跟着缩放定位，镜头一 zoom 就偏。已删，回默认。
 */
class SustainSplash extends FlxSprite
{
	public static var defaultNoteHoldSplash(default, never):String = 'noteSplashes/holdSplashes/holdSplash';

	/** 跟随的箭头 */
	public var strumNote:StrumNote;
	/** 0-3 = 我方四轨，4-7 = 对方四轨 */
	public var laneIdx:Int = -1;
	/** 长按结束的绝对时间（ms，Conductor.songPosition 口径） */
	public var holdEndT:Float = 0;
	/** 起喷溅时的 songPosition，用于松手判定的宽限窗口 */
	public var splashStartT:Float = 0;
	/** 进入收尾（end 段）的时刻，兜底回收用（v316） */
	public var endingT:Float = 0;
	/** 是否已经 setup 过（超性 tick 用它判断要不要重新起一条） */
	public var started:Bool = false;
	/** 只按时间收尾、不看 strum 是否回 static（超级性能模式用：那档没有逐颗命中，strum 不会持续 confirm） */
	public var byTimeOnly:Bool = false;

	/** v282：喷溅着色器 —— 与 NoteSplash 同一套 PixelSplashShader，
	 *  挂上之后长按喷溅会跟随箭头颜色，也能被 noteNoShader / 颜色设置统一管。 */
	public var rgbShader:NoteSplash.PixelSplashShaderRef;

	/** v285：纵向微调（px）。正数 = 往下。实测横坐标已对齐，纵向差 40。
	 *  v293：由 10 改为 15（在上一版基础上再下移 5px）。 */
	static inline var SPLASH_Y_NUDGE:Float = 15;

	var hasAtlas:Bool = false;
	/** v340：长条图集缺失、退回短喷溅图集时为 true（动画名要按 note1/note2/note3 注册） */
	var fallbackAtlas:Bool = false;
	/** 是否已进收尾（end 段）。v316：改为 public —— PlayState 的两条 tick 路径要判它来决定「不能复用这个实例」 */
	public var ending:Bool = false;

	// ===== v302：HSlice 式三段（start → hold → end）=====
	// HSlice 的 holdCover 是 start/hold/end 三段动画，起手有独立起手帧、收尾有独立收尾帧。
	// 本图集里其实一直带着 start0000（旧版只注册了 hold/end，等于把 start 白扔了），v302 起用上。
	static inline var PHASE_NONE = 0;
	static inline var PHASE_START = 1;
	static inline var PHASE_HOLD = 2;
	static inline var PHASE_END = 3;
	var phase:Int = PHASE_NONE;
	/** start 帧停留时长（ms）：图集只有 1 帧 start，停这么久再进循环，才有 HSlice 那种「顿一下再起」的起手感 */
	static inline var START_HOLD_MS:Float = 70;
	var startPhaseT:Float = 0;
	/** 图集缺失时只报一次，别每帧刷屏 */
	static var warnedMissing:Bool = false;

	// ===== v280 诊断：把状态落到 exe 同目录的 holdSplash_debug.txt =====
	// Windows release 版 trace 看不到（无控制台），所以直接写文件。限 600 行，避免拖慢。
	static var dbgLines:Int = 0;
	public static function dbg(msg:String):Void
	{
		#if sys
		if (dbgLines > 600) return;
		dbgLines++;
		try
		{
			var f:sys.io.FileOutput = sys.io.File.append('holdSplash_debug.txt', false);
			f.writeString('[t=' + Std.int(Conductor.songPosition) + '] ' + msg + '\n');
			f.close();
		}
		catch (e:Dynamic) {}
		#end
	}

	/** 松手判定宽限（ms）：起喷溅后这段时间内不因 strum 回 static 收尾 */
	static inline var RELEASE_GRACE_MS:Float = 300;

	public function new()
	{
		super();

		// 图集不存在时不能硬读：Paths.getSparrowAtlas 会拿 null 图去解析 xml 并崩掉。
		// 所以先确认文件在，再决定要不要真的加载；缺图时退化成不可见，不影响游玩。
		var atlasReady:Bool = false;
		#if sys
		var p1:String = Paths.modsImages(defaultNoteHoldSplash);
		var p2:String = 'assets/shared/images/' + defaultNoteHoldSplash + '.png';
		var p3:String = 'assets/images/' + defaultNoteHoldSplash + '.png';
		atlasReady = FileSystem.exists(p1) || FileSystem.exists(p2) || FileSystem.exists(p3);

		if (!warnedMissing)
		{
			warnedMissing = true;
			if (!atlasReady) dbg('图集缺失 p1=' + p1 + ' | p2=' + p2 + ' | p3=' + p3 + ' => 长按喷溅不可能显示');
			else dbg('图集命中 ' + (FileSystem.exists(p2) ? p2 : (FileSystem.exists(p3) ? p3 : p1)));
		}
		#else
		atlasReady = true;
		#end

		// v340：不再「先判文件在不在」再决定读不读 —— 那条判断一旦因为工作目录/打包差异失手，
		// 整条长条特效就永久隐身（hasAtlas=false）。现在一律尝试加载，失败再退到短喷溅图集兜底。
		if (atlasReady)
		{
			try { frames = Paths.getSparrowAtlas(defaultNoteHoldSplash); } catch (e:Dynamic) { frames = null; }
			hasAtlas = (frames != null && frames.numFrames > 0);
		}
		if (!hasAtlas)
		{
			// 兜底：用短喷溅图集（noteSplashes）撑起 start/hold/end 三段，至少能看到特效
			try
			{
				frames = Paths.getSparrowAtlas('noteSplashes');
				hasAtlas = (frames != null && frames.numFrames > 0);
				fallbackAtlas = hasAtlas;
				if (hasAtlas) dbg('长条图集缺失，改用 noteSplashes 兜底');
			}
			catch (e:Dynamic) { frames = null; hasAtlas = false; }
		}

		// v283：着色器 —— 与 NoteSplash 同一套 PixelSplashShader。
		// 注意 PixelSplashShaderRef 的语义：mult 是「染色强度」，
		// copyValues(null) 会把 mult 置 0（= 不着色，走图集原色）；
		// 上一版把 rgb 写 1 且 mult 写 1，等于全强度白色覆盖 —— 这就是喷溅变白的原因。
		rgbShader = new NoteSplash.PixelSplashShaderRef();
		rgbShader.copyValues(null);
		shader = ClientPrefs.data.noteNoShader ? null : rgbShader.shader;

		if (hasAtlas && fallbackAtlas)
		{
			// v340：兜底图集（短喷溅那套帧名 note1-0 / note2-0 / note3-0 ...）
			try
			{
				animation.addByPrefix('start', 'note1', 24, false);
				animation.addByPrefix('hold', 'note2', 24, true);
				animation.addByPrefix('end', 'note3', 24, false);
			}
			catch (e:Dynamic) {}
			offset.set(0, 0);
			antialiasing = ClientPrefs.data.antialiasing;
			dbg('fallback 动画 start=' + (animation.getByName('start') != null)
				+ ' hold=' + (animation.getByName('hold') != null)
				+ ' end=' + (animation.getByName('end') != null));
		}
		else if (hasAtlas)
		{
			// v302：三段（HSlice 口径）
			animation.addByPrefix('start', 'start', 24, false);
			animation.addByPrefix('hold', 'hold', 24, true);
			animation.addByPrefix('end', 'end', 24, false);
			// v283：offset 归零 —— 位置在 setupHoldSplash 里按原版 NoteSplash 的公式对齐箭头
			offset.set(0, 0);
			antialiasing = ClientPrefs.data.antialiasing;
			dbg('hasAtlas=true 帧数=' + frames.numFrames + ' animHold=' + (animation.getByName('hold') != null)
				+ ' animEnd=' + (animation.getByName('end') != null)
				+ ' animStart=' + (animation.getByName('start') != null)
				+ ' frameW=' + frameWidth + ' frameH=' + frameHeight);
		}
		else
		{
			// 没有图集时给一张 1x1 透明图，保证对象可用、不崩
			makeGraphic(1, 1, 0x00000000);
			offset.set(0, 0);
		}

		// v320：长条喷溅同样跟随 4/n（位置公式已按 arrowScale 缩，尺寸不缩会盖住邻列）
		scale.set(MultiK.splashScale());

		// v279：不要设 scrollFactor（JSE 原版没有这一行，走默认 1,1）
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (strumNote == null) return;

		// v294：喷溅总开关关掉时，「更好的长条特效」开着也不该出长条喷溅 —— 已经在场上的当场清掉。
		// 普通模式看 splashFx，超级性能模式看 spSplashFx（跟各自的短喷溅用同一个开关）。
		if (!ClientPrefs.data.spBetterHoldSplash
			|| !(ClientPrefs.data.superPerf ? ClientPrefs.data.spSplashFx : ClientPrefs.data.splashFx))
		{
			disposeNow();
			return;
		}

		// 位置 / 显隐 / 透明度全程跟着箭头
		// v283：每帧跟随也用同一定位公式，否则 update 会把 setup 里对齐好的位置拽回箭头左上角
		setPosition(strumNote.x - Note.swagWidth * MultiK.arrowScale() * 0.95, strumNote.y - Note.swagWidth * MultiK.arrowScale() + SPLASH_Y_NUDGE);
		visible = strumNote.visible;
		// v297：长条喷溅和普通喷溅吃同一个「打击特效透明度」
		alpha = ClientPrefs.data.splashAlpha * strumNote.alpha;
		// v347：透明度被存成 0 时整条特效「完全不出」，给个可见下限（与短喷溅同一口径）
		if (alpha < 0.03) alpha = 0.6;

		// v347：出池 / 复用对象必须复活，否则 exists=false 永远不画
		if (!exists || !alive)
		{
			revive();
			exists = true;
		}

		if (!hasAtlas) return;

		// v302：start 帧停够时长就进 hold 循环（HSlice 的 start→hold 切换）
		if (phase == PHASE_START && Conductor.songPosition - startPhaseT >= START_HOLD_MS) playHold();

		// v302：收尾中直接返回（end 段只负责播完）
		// v316：兜底 —— 收尾帧播不完 / 被切时也要回收，避免冻在最后一帧一直亮着
		if (ending || phase == PHASE_END)
		{
			if (ending && endingT > 0 && Conductor.songPosition - endingT > 900) kill();
			return;
		}

		// 松手：strum 回到静止帧，收尾。
		// 带 RELEASE_GRACE_MS 宽限：自动演奏的 resetAnim 会让 strum 0.18 秒后自己回 static，
		// 不加宽限的话刚起就被收掉（这就是「开了看不见」的第二个原因）。
		// v282：松手判定只在「真需要按住」的情况下用。
		// guitarHeroSustains 开着（默认就是开）时长条按一下就整条算完，strum 立刻回 static，
		// 按这个判断会当场把喷溅收掉 —— 那正是「普通模式完全没有长按喷溅」的原因。
		if (!byTimeOnly && !ClientPrefs.data.guitarHeroSustains)
		{
			var isStatic:Bool = (strumNote.animation != null
				&& strumNote.animation.curAnim != null
				&& strumNote.animation.curAnim.name == 'static');
			if (isStatic && (Conductor.songPosition - splashStartT) > RELEASE_GRACE_MS)
			{
				dbg('finish 原因=松手 static lane=' + laneIdx + ' 存活=' + Std.int(Conductor.songPosition - splashStartT) + 'ms');
				finish();
				return;
			}
		}

		// 到点：长按结束
		if (holdEndT > 0 && Conductor.songPosition >= holdEndT)
		{
			dbg('finish 原因=到点 lane=' + laneIdx + ' holdEndT=' + Std.int(holdEndT));
			finish();
		}
	}

	/**
	 * 起一条长按喷溅。
	 * @param strum      跟随的箭头
	 * @param lane       0-3 我方 / 4-7 对方
	 * @param endT       长按结束的绝对时间（ms）
	 */
	public function setupHoldSplash(strum:StrumNote, lane:Int, endT:Float):Void
	{
		strumNote = strum;
		laneIdx = lane;
		holdEndT = endT;
		// v302：超性 tick 每帧都会调 setup，不能每帧刷新起始时间戳（否则松手宽限永远不过期）
		var wasStarted:Bool = started;
		if (!wasStarted) splashStartT = Conductor.songPosition;
		ending = false;
		started = true;
		// v297：起手就用「打击特效透明度」，update 每帧也会重算
		alpha = ClientPrefs.data.splashAlpha;
		if (alpha < 0.03) alpha = 0.6;
		visible = true;
		// v347：池化复用一律复活（recycle 递回来的是 dead 对象）
		revive();
		exists = true;

		if (!hasAtlas) return;

		// v314：致命坑 —— finish() 里挂的 animation.finishCallback = kill() 是**挂在 Animation 对象上**的，
		// 复用同一个实例起第二条长条时它还留着，于是新的 start 播完一帧（非循环）就立刻 kill()，
		// 表现正是「上一条有喷溅、下一条没有、再下一条又有」。每次重新 setup 必须先摘掉这个回调。
		animation.finishCallback = null;

		// 只在「新起一条」时才重置动画，避免超性下每帧调用把动画拽回第 0 帧
		// v302：上一轮已经收尾（PHASE_END）时也要重起，否则复用同一个实例会停在 end 帧
		if (!wasStarted || phase == PHASE_END || phase == PHASE_NONE || animation.curAnim == null) playStart();

		// v283：对齐箭头 —— 直接用原版 NoteSplash.setupNoteSplash 的定位公式，
		// 不再自己叠 sqrt2 偏移（上一版那样整块会飘到箭头左上外面去）。
		setPosition(strum.x - Note.swagWidth * MultiK.arrowScale() * 0.95, strum.y - Note.swagWidth * MultiK.arrowScale() + SPLASH_Y_NUDGE);
		scale.set(MultiK.splashScale());   // v320：复用实例也要重设，设置改动后不出错

		// v283：颜色跟着该列箭头的全局配色走（Note.globalRgbShaders 就是箭头自己的 RGBPalette）。
		// 取不到时 copyValues(null) 把 mult 置 0，回到图集原色，不会再被染白。
		if (shader != null && rgbShader != null)
		{
			var dir:Int = lane & 3;
			var pal:RGBPalette = null;
			if (dir >= 0 && dir < Note.globalRgbShaders.length) pal = Note.globalRgbShaders[dir];
			rgbShader.copyValues(pal);
		}
		dbg('setup lane=' + lane + ' endT=' + Std.int(endT) + ' now=' + Std.int(Conductor.songPosition)
			+ ' hasAtlas=' + hasAtlas + ' alive=' + alive + ' exists=' + exists
			+ ' x=' + Std.int(x) + ' y=' + Std.int(y) + ' a=' + alpha + ' vis=' + visible
			+ ' curAnim=' + (animation.curAnim == null ? 'null' : animation.curAnim.name));
	}

	// ===== v302：三段切换（HSlice 口径）=====

	/** 起手段：图集有 start 就播 start 并停 START_HOLD_MS，否则直接进 hold */
	function playStart():Void
	{
		animation.finishCallback = null;   // v314：见 setupHoldSplash 注释
		if (animation.getByName('start') != null)
		{
			phase = PHASE_START;
			startPhaseT = Conductor.songPosition;
			animation.play('start', true, false, 0);
			if (animation.curAnim != null)
			{
				animation.curAnim.looped = false;
				animation.curAnim.frameRate = 24;
			}
			setClip();
			return;
		}
		playHold();
	}

	/** 循环段 */
	function playHold():Void
	{
		animation.finishCallback = null;   // v314：loop 段不需要 finish 回调，避免继承上一条的 kill
		phase = PHASE_HOLD;
		animation.play('hold', true, false, 0);
		if (animation.curAnim != null)
		{
			animation.curAnim.looped = true;
			animation.curAnim.frameRate = 24;
		}
		setClip();
	}

	/** HSlice 的裁剪口径：显示期裁到一帧大小（像素关卡再上移 210 对准长条区），end 段放开 */
	function setClip():Void
	{
		clipRect = new flixel.math.FlxRect(0, !PlayState.isPixelStage ? 0 : -210, frameWidth, frameHeight);
	}

	/** 收尾：播一次 end 再销毁 */
	public function finish():Void
	{
		if (ending) return;
		ending = true;
		endingT = Conductor.songPosition;
		started = false;
		phase = PHASE_END;

		if (!hasAtlas)
		{
			kill();
			return;
		}

		// v302：end 段放开裁剪（HSlice 同款：end 会溢出到整张图外圈）
		clipRect = null;
		animation.play('end', true, false, 0);
		if (animation.curAnim != null)
		{
			animation.curAnim.looped = false;
			// v302：收尾帧率 22~25 随机（HSlice 是 rnd.int(22,26)），避免同轨多条同时收尾完全同拍
			animation.curAnim.frameRate = 22 + Std.random(4);
		}
		animation.finishCallback = function(_) kill();
	}

	/** 直接丢掉（重开 / 关开关时用），不播 end */
	public function disposeNow():Void
	{
		ending = true;
		started = false;
		phase = PHASE_NONE;
		clipRect = null;
		strumNote = null;
		kill();
	}
}