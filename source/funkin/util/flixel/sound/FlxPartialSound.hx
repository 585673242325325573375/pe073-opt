package funkin.util.flixel.sound;

import openfl.media.Sound;

/**
 * Fallback shim: loads whole file instead of a cropped range.
 * Shape expected by H-Slice: FlxPartialSound.partialLoadFromFile(path, start, end).future.onComplete(function(sound:Sound){}).
 */
class FlxPartialSound
{
	public var future:PartialFuture;

	public function new(?source:Sound)
	{
		future = new PartialFuture(source);
	}

	public static function partialLoadFromFile(path:String, start:Float = 0, ?end:Float):FlxPartialSound
	{
		var s:Sound = null;
		try
		{
			s = Sound.fromFile(path);
		}
		catch (e:Dynamic)
		{
			s = null;
		}
		return new FlxPartialSound(s);
	}

	public function destroy():Void {}
}

class PartialFuture
{
	public var sound:Sound;

	public function new(?sound:Sound)
	{
		this.sound = sound;
	}

	public function onComplete(cb:Sound->Void):Void
	{
		if (sound != null) cb(sound);
	}
}
