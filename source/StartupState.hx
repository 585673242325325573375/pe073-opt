package;

import flixel.input.keyboard.FlxKey;

class StartupState extends MusicBeatState
{
	var logo:FlxSprite;
	var skipTxt:FlxText;

	var maxIntros:Int = 7;
	var date:Date = Date.now();

	var canChristmas = false;
	var canAutism = false;

	// 是否已经在离开本状态 —— 防止 tween 回调 / 视频回调 / 兜底计时三方同时切状态
	private var leaving:Bool = false;

	private function gotoTitle(reason:String):Void
	{
		if (leaving) return;
		leaving = true;
		BootLog.log('StartupState', '进入标题页：' + reason);
		FlxG.switchState(TitleState.new);
	}

	// 本状态级兜底：无论走了哪条分支、回调有没有触发，到点一律推进
	private function armBailout(seconds:Float):Void
	{
		new FlxTimer().start(seconds, function(_) {
			if (FlxG.state == this) gotoTitle('开场兜底计时 ' + seconds + 's');
		});
	}

	private var vidSprite:VideoSprite = null;
	private function startVideo(name:String, ?library:String = null, ?callback:Void->Void = null, canSkip:Bool = true, loop:Bool = false, playOnLoad:Bool = true)
	{
		#if VIDEOS_ALLOWED
		var foundFile:Bool = false;
		var fileName:String = Paths.video(name, library);

		#if sys
		if (FileSystem.exists(fileName))
		#else
		if (OpenFlAssets.exists(fileName))
		#end
		foundFile = true;

		if (foundFile)
		{
			vidSprite = new VideoSprite(fileName, false, canSkip, loop);

			// Finish callback
			function onVideoEnd()
			{
				gotoTitle('片头视频播放结束');
			}
			vidSprite.finishCallback = (callback != null) ? callback.bind() : onVideoEnd;
			vidSprite.onSkip = (callback != null) ? callback.bind() : onVideoEnd;
			insert(0, vidSprite);

			if (playOnLoad)
				vidSprite.videoSprite.play();

			// 加壳版：hxvlc 解码失败 / 播放结束事件不回调时，12 秒后强制进标题页
			var vidGuard = new FlxTimer();
			vidGuard.start(12, function(_) {
				if (FlxG.state == this) gotoTitle('片头视频回调超时兜底');
			});
			return vidSprite;
		}
		else {
			FlxG.log.error("Video not found: " + fileName);
			new FlxTimer().start(0.1, function(tmr:FlxTimer) {
				doIntro();
			});
		}
		#else
		FlxG.log.warn('Platform not supported!');
		new FlxTimer().start(0.1, function(tmr:FlxTimer) {
			doIntro();
		});
		#end
		return null;
	}

	override public function create():Void
	{
		BootLog.log('StartupState', 'create 开始');
		if (date.getMonth() == 11 && date.getDate() >= 16 && date.getDate() <= 31) //Only triggers if the date is between 12/16 and 12/31
		{
			canChristmas = true;
			maxIntros += 1; //JOLLY SANTA!!!
		}
		#if APRIL_FOOLS
			else if (date.getMonth() == 3 && date.getDate() == 1) // funny
			{
				if (!ClientPrefs.disableAprilFools)
				{
				canAutism = true;
				maxIntros += 1; //autism!!!!!!!!!!!!!!!!!!!!!!oubgrebiugerbiuegrs
				// burger
				}
			}
		#end
		FlxTransitionableState.skipNextTransIn = true;
		FlxTransitionableState.skipNextTransOut = true;
		BootLog.log('StartupState', '圣诞分支=' + canChristmas + ' 愚人节分支=' + canAutism);
		logo = new FlxSprite().loadGraphic(Paths.image('sillyLogo', 'splash'));
		logo.scrollFactor.set();
		logo.screenCenter();
		logo.alpha = 0;
		logo.active = true;
		add(logo);

		skipTxt = new FlxText(0, FlxG.height, 0, 'Press ENTER To Skip', 16);
		skipTxt.setFormat("Comic Sans MS Bold", 18, FlxColor.WHITE, LEFT, OUTLINE, FlxColor.BLACK);
		skipTxt.borderSize = 1.5;
		skipTxt.antialiasing = true;
		skipTxt.scrollFactor.set();
		skipTxt.alpha = 0;
		skipTxt.y -= skipTxt.textField.textHeight;
		if (vidSprite != null)
			insert(1, skipTxt);
		else
			add(skipTxt);

		FlxTween.tween(skipTxt, {alpha: 1}, 1);

		new FlxTimer().start(0.1, function(tmr:FlxTimer) {
			doIntro();
		});

		super.create();
	}

	function onIntroDone(?fadeDelay:Float = 0) {
		if (logo == null) {
			gotoTitle('开场 logo 为空，直接进标题页');
			return;
		}
		FlxTween.tween(logo, {alpha: 0}, 1, {
			startDelay: fadeDelay,
			ease: FlxEase.linear,
			onComplete: function(_) {
				gotoTitle('开场 logo 动画结束');
			}
		});
	}

	function doIntro() {
		#if debug // for testing purposes
			startVideo('broCopiedDenpa', 'splash');
		#else
		// 只从真正可用的分支里抽签：不再 0..7 硬随机，也不再用递归重播兜底。
		// 递归在分支缺失时会反复重开动画——表现就是"画面不动、内存和帧率一直跳"。
		var pool:Array<Int> = [0, 1, 2, 3];
		#if VIDEOS_ALLOWED
		pool.push(4);
		pool.push(5);
		#end
		if (canChristmas) pool.push(6);
		if (canAutism) pool.push(7);

		final theIntro:Int = pool[FlxG.random.int(0, pool.length - 1)];
		BootLog.log('StartupState', '开场分支 = $theIntro（候选 ' + pool.length + ' 个，圣诞=' + canChristmas + '）');

		// 状态级兜底：无论这条分支的回调是否触发，20 秒后一律推进
		armBailout(20);

		switch (theIntro) {
			case 0:
				FlxG.sound.play(Paths.sound('startup', 'splash'));
				logo.scale.set(0.1,0.1);
				logo.updateHitbox();
				logo.screenCenter();
				FlxTween.tween(logo, {alpha: 1, "scale.x": 1, "scale.y": 1}, 0.95, {ease: FlxEase.expoOut, onComplete: _ -> onIntroDone()});
			case 1:
				FlxG.sound.play(Paths.sound('startup', 'splash'));
				FlxG.sound.play(Paths.sound('FIREINTHEHOLE', 'splash'));
				logo.loadGraphic(Paths.image('lobotomy', 'splash'));
				logo.scale.set(0.1,0.1);
				logo.updateHitbox();
				logo.screenCenter();
				FlxTween.tween(logo, {alpha: 1, "scale.x": 1, "scale.y": 1}, 1.35, {ease: FlxEase.expoOut, onComplete: _ -> onIntroDone()});
			case 2:
				FlxG.sound.play(Paths.sound('screwedEngine', 'splash'));
				logo.loadGraphic(Paths.image('ScrewedLogo', 'splash'));
				logo.scale.set(0.1,0.1);
				logo.updateHitbox();
				logo.screenCenter();
				FlxTween.tween(logo, {alpha: 1, "scale.x": 1, "scale.y": 1}, 1.35, {ease: FlxEase.expoOut, onComplete: _ -> onIntroDone(0.6)});
			case 3:
				// secret muaahahhahhahaahha
				FlxG.sound.play(Paths.sound('tada', 'splash'));
				logo.loadGraphic(Paths.image('JavaScriptLogo', 'splash'));
				logo.scale.set(0.1,0.1);
				logo.updateHitbox();
				logo.screenCenter();
				FlxTween.tween(logo, {alpha: 1, "scale.x": 1, "scale.y": 1}, 1.35, {ease: FlxEase.expoOut, onComplete: _ -> onIntroDone(0.6)});
			case 4:
				startVideo('bambiStartup', 'splash');
			case 5:
				startVideo('broCopiedDenpa', 'splash');
			case 6:
				FlxG.sound.play(Paths.sound('JollySanta', 'splash'));
				logo.loadGraphic(Paths.image('JollySantaLogo', 'splash'));
				logo.scale.set(0.1,0.1);
				logo.updateHitbox();
				logo.screenCenter();
				FlxTween.tween(logo, {alpha: 1, "scale.x": 1, "scale.y": 1}, 2, {ease: FlxEase.expoOut, onComplete: _ -> onIntroDone(1.5)});
			case 7:
				FlxG.sound.play(Paths.sound('aprilFools', 'splash'));
				logo.loadGraphic(Paths.image('autism', 'splash'));
				logo.scale.set(0.1,0.1);
				logo.updateHitbox();
				logo.screenCenter();
				FlxTween.tween(logo, {alpha: 1, "scale.x": 1, "scale.y": 1}, 0.95, {ease: FlxEase.linear, onComplete: _ -> onIntroDone()});
			default:
				FlxG.sound.play(Paths.sound('startup', 'splash'));
				logo.scale.set(0.1, 0.1);
				logo.updateHitbox();
				logo.screenCenter();
				FlxTween.tween(logo, {alpha: 1, "scale.x": 1, "scale.y": 1}, 0.95, {ease: FlxEase.expoOut, onComplete: _ -> onIntroDone()});
		}
		#end
	}

	override function update(elapsed:Float)
	{
		if (FlxG.keys.justPressed.ENTER) gotoTitle('按 Enter 跳过开场');
		else if (FlxG.keys.justPressed.SPACE) gotoTitle('按空格跳过开场');
		super.update(elapsed);
	}
}
