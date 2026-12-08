package funkin.util.flixel.sound;

import openfl.media.Sound;

/**
 * 占位实现：funkin.vis 已下架，这里只保证 API 存在。
 * 不做区间裁剪，直接把整段音频返回（预览可播，但不是从中间开始）。
 */
class FlxPartialSound
{
	public static function partialLoadFromFile(path:String, start:Float, ?end:Float = -1):PartialLoadResult
	{
		var snd:Sound = null;
		try
		{
			snd = Sound.fromFile(path);
		}
		catch (e:Dynamic)
		{
			trace('FlxPartialSound stub: failed to load $path ($e)');
		}
		return new PartialLoadResult(snd);
	}
}

class PartialLoadResult
{
	public var future(default, null):PartialLoadFuture;

	public function new(?snd:Sound)
	{
		future = new PartialLoadFuture(snd);
	}
}

class PartialLoadFuture
{
	var snd:Sound;

	public function new(?snd:Sound)
	{
		this.snd = snd;
	}

	public function onComplete(cb:Sound->Void):Void
	{
		if (snd != null) cb(snd);
	}
}
