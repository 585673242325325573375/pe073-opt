package objects;

import backend.ChartCache;
import backend.ClientPrefs;
import backend.Conductor;
import flixel.FlxG;
import flixel.group.FlxGroup.FlxTypedGroup;
import states.PlayState;

/**
 * v261：TE 式绘制层跳过（实验，默认关闭）
 *
 * 和「更好的箭头吞食 / 跳读」的根本区别：
 *   旧路径在「生成层」抽样 —— 少建 Note 对象，箭头是真的不存在，Skipped 越大屏幕越稀；
 *   这一层在「绘制层」跳过 —— 对象从固定池里取，按像素间距决定画不画，
 *   画出来的间距恒定在几像素，观感连续；被跳过的只计数，不影响判定。
 *
 * 只在「超级性能模式 + 整表 .hcc 缓存」下接管绘制，普通模式一概不碰。
 * 长条复用 v259 的 spMergedSus 定位：一张 hold 贴图拉满整条，不再逐格建对象。
 */
class SpNoteLayer extends FlxTypedGroup<Note>
{
	public var rendered:Int = 0;
	public var skipped:Int = 0;

	inline static var SLOTS:Int = 8;      // 0-3 我方，4-7 对手
	inline static var PER_SLOT:Int = 56;  // 每列同屏普通箭头上限
	inline static var PER_HOLD:Int = 12;  // 每列同屏长条上限
	inline static var SKIP_PX:Float = 3;  // 相邻两颗之间至少隔几像素

	var normal:Array<Array<Note>> = [];
	var holds:Array<Array<Note>> = [];
	var nCur:Array<Int> = [];
	var hCur:Array<Int> = [];
	var lastT:Array<Float> = [];

	public function new()
	{
		super();
		active = false;   // 只绘制，不跑 update

		for (s in 0...SLOTS)
		{
			var lane:Int = s % 4;
			var opp:Bool = s >= 4;

			var arrN:Array<Note> = [];
			for (k in 0...PER_SLOT) arrN.push(makeNote(lane, opp, false, null));
			normal.push(arrN);

			var head:Note = makeNote(lane, opp, false, null);
			head.visible = false;
			var arrH:Array<Note> = [];
			for (k in 0...PER_HOLD) arrH.push(makeNote(lane, opp, true, head));
			holds.push(arrH);

			nCur.push(0);
			hCur.push(0);
			lastT.push(-1e9);
		}
	}

	function makeNote(lane:Int, opp:Bool, sus:Bool, prev:Note):Note
	{
		var n:Note = new Note(0, lane, prev, sus);
		n.mustPress = !opp;
		n.ignoreNote = true;
		n.visible = false;
		n.exists = true;
		if (sus)
		{
			n.animation.play(Note.colArray[lane % Note.colArray.length] + 'hold');
			n.alpha = 1;
			n.multAlpha = 1;
		}
		add(n);
		return n;
	}

	/** 每帧：把 [now-60ms, now+limit] 窗口里该画的箭头填进池，按像素间距跳过其余的 */
	public function assign(now:Float, limit:Float):Void
	{
		rendered = 0;
		skipped = 0;

		// 上一帧的画过的先全部收起来
		for (s in 0...SLOTS)
		{
			for (k in 0...nCur[s]) normal[s][k].visible = false;
			for (k in 0...hCur[s]) holds[s][k].visible = false;
			nCur[s] = 0;
			hCur[s] = 0;
			lastT[s] = -1e9;
		}

		if (ChartCache.times == null) return;
		var ps:PlayState = PlayState.instance;
		if (ps == null || ps.playerStrums == null || ps.opponentStrums == null) return;

		var speed:Float = ps.songSpeed / ps.playbackRate;
		if (speed < 0.01) speed = 0.01;
		var pxPerMs:Float = 0.45 * speed;
		var skipMs:Float = SKIP_PX / pxPerMs;
		if (skipMs < 1.0) skipMs = 1.0;   // 同毫秒的和弦靠 per-lane 的 lastT 分开判，不会被整组吃掉

		// 窗口按「屏幕能装住多少毫秒」收紧：spawnTime 的 2000ms 在亿级谱面里是几百万颗，
		// 逐颗走一遍每帧就废了。这里同 spHorizonLimit 的算法，只留真正看得见的那一段。
		var horizon:Float = (FlxG.height + 140.0) / pxPerMs;
		if (horizon > limit) horizon = limit;
		if (horizon < 120.0) horizon = 120.0;

		var start:Int = ChartCache.upperBoundTime(now - 60);
		var end:Int = ChartCache.upperBoundTime(now + horizon);
		if (end <= start) return;

		var stepCrochet:Float = Conductor.stepCrochet;
		if (stepCrochet < 1) stepCrochet = 1;

		var i:Int = start;
		while (i < end)
		{
			var p:Int = ChartCache.packs[i];
			var t:Float = ChartCache.times[i] + ((p >>> 25) & 127) / 128.0;
			var lane:Int = p & 7;
			if (lane > 3) lane = lane & 3;
			var mustP:Bool = (p & (1 << 13)) != 0;
			var slot:Int = (mustP ? 0 : 4) + lane;
			var susMs:Float = ChartCache.susLens[i];

			if (susMs > 0)
			{
				// 长条：一条 hold 拉满整条（v259 的 spMergedSus）
				if (hCur[slot] < PER_HOLD)
				{
					var n:Note = holds[slot][hCur[slot]++];
					n.strumTime = t;
					n.noteData = lane;
					n.mustPress = mustP;
					n.isSustainNote = true;
					n.sustainLength = susMs;
					n.visible = true;

					var segs:Int = Std.int(Math.max(1, Math.floor(susMs / stepCrochet)));
					n.spMergedSus = segs;
					n.spStepMs = stepCrochet;

					var segScale:Float = stepCrochet / 100 * 1.05 * speed;
					segScale *= Note.SUSTAIN_SIZE / n.frameHeight;
					segScale /= ps.playbackRate;
					n.scale.y = segScale * segs;
					n.updateHitbox();
					n.correctionOffset = ClientPrefs.data.downScroll ? 0 : n.height / 2;

					var strum:StrumNote = (mustP ? ps.playerStrums : ps.opponentStrums).members[lane];
					if (strum != null) n.followStrumNote(strum, stepCrochet, speed);
					rendered++;
				}
				else skipped++;
			}
			else
			{
				// 普通箭头：和这一列上一颗的间距不到 SKIP_PX 就跳过（只计数）
				if (t - lastT[slot] >= skipMs && nCur[slot] < PER_SLOT)
				{
					var n:Note = normal[slot][nCur[slot]++];
					n.strumTime = t;
					n.noteData = lane;
					n.mustPress = mustP;
					n.isSustainNote = false;
					n.spMergedSus = 1;
					n.visible = true;
					n.alpha = 1;

					var strum:StrumNote = (mustP ? ps.playerStrums : ps.opponentStrums).members[lane];
					if (strum != null) n.followStrumNote(strum, stepCrochet, speed);
					lastT[slot] = t;
					rendered++;
				}
				else skipped++;
			}

			// v263.1：不再逐颗 i++ —— 密集谱面一屏 2000ms 里可能有几十万颗，
			// 逐颗走一遍每帧就废了（帧率直接掉到 150 以下）。这里按 skipMs 二分跳步：
			// 直接定位到「时间 >= 当前颗 + skipMs」的下一颗，被越过的全部计入 skipped。
			// 跳步量恒定 =(屏高/3px)≈286 颗/帧，和谱面密度无关。
			var j:Int = ChartCache.upperBoundTime(t + skipMs);
			if (j <= i) j = i + 1;
			if (j > end) j = end;
			if (j - i - 1 > 0) skipped += (j - i - 1);
			i = j;
		}
	}
}
