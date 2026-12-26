package objects;

/**
 * 更好的长条特效（v277）：JSE 式「长按持续喷溅」。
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
 *  - 松手判定沿用 JSE：strum 回到 static 就立刻收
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
	/** 是否已经 setup 过（超性 tick 用它判断要不要重新起一条） */
	public var started:Bool = false;
	/** 只按时间收尾、不看 strum 是否回 static（超级性能模式用：那档没有逐颗命中，strum 不会持续 confirm） */
	public var byTimeOnly:Bool = false;

	var hasAtlas:Bool = false;
	var ending:Bool = false;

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
		#else
		atlasReady = true;
		#end

		if (atlasReady)
		{
			frames = Paths.getSparrowAtlas(defaultNoteHoldSplash);
			hasAtlas = (frames != null);
		}

		if (hasAtlas)
		{
			animation.addByPrefix('hold', 'hold', 24, true);
			animation.addByPrefix('end', 'end', 24, false);
			offset.set(106.25, 100);
			antialiasing = ClientPrefs.data.antialiasing;
		}
		else
		{
			// 没有图集时给一张 1x1 透明图，保证对象可用、不崩
			makeGraphic(1, 1, 0x00000000);
			offset.set(0, 0);
		}

		scrollFactor.set();
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (strumNote == null) return;

		// 位置 / 显隐 / 透明度全程跟着箭头
		setPosition(strumNote.x, strumNote.y);
		visible = strumNote.visible;
		alpha = strumNote.alpha;

		if (!hasAtlas) return;

		// 松手：strum 回到静止帧，立刻收尾（超性那档只看时间，不做这个判断）
		if (!byTimeOnly && !ending && animation.curAnim != null && animation.curAnim.name == 'hold'
			&& strumNote.animation != null && strumNote.animation.curAnim != null
			&& strumNote.animation.curAnim.name == 'static')
		{
			finish();
			return;
		}

		// 到点：长按结束
		if (!ending && animation.curAnim != null && animation.curAnim.name == 'hold'
			&& holdEndT > 0 && Conductor.songPosition >= holdEndT)
			finish();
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
		ending = false;
		started = true;
		alpha = 1;
		visible = true;

		if (!hasAtlas) return;

		// 只在「新起一条」时才重置动画，避免超性下每帧调用把动画拽回第 0 帧
		if (animation.curAnim == null || animation.curAnim.name != 'hold')
		{
			animation.play('hold', true, false, 0);
			if (animation.curAnim != null)
			{
				animation.curAnim.looped = true;
				animation.curAnim.frameRate = 24;
			}
		}

		setPosition(strum.x, strum.y);
	}

	/** 收尾：播一次 end 再销毁 */
	public function finish():Void
	{
		if (ending) return;
		ending = true;
		started = false;

		if (!hasAtlas)
		{
			kill();
			return;
		}

		animation.play('end', true, false, 0);
		if (animation.curAnim != null)
		{
			animation.curAnim.looped = false;
			animation.curAnim.frameRate = 24;
		}
		animation.finishCallback = function(_) kill();
	}

	/** 直接丢掉（重开 / 关开关时用），不播 end */
	public function disposeNow():Void
	{
		ending = true;
		started = false;
		strumNote = null;
		kill();
	}
}