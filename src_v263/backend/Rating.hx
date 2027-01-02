package backend;

import backend.ClientPrefs;

class Rating
{
	public var name:String = '';
	public var image:String = '';
	public var hitWindow:Null<Int> = 0; //ms
	public var ratingMod:Float = 1;
	public var score:Int = 350;
	public var noteSplash:Bool = true;
	public var hits:Int = 0;

	public function new(name:String)
	{
		this.name = name;
		this.image = name;
		this.hitWindow = 0;

		var window:String = name + 'Window';
		try
		{
			this.hitWindow = Reflect.field(ClientPrefs.data, window);
		}
		catch(e) FlxG.log.error(e);
	}

	public static function loadDefault():Array<Rating>
	{
		// Perfect 排最前：窗口最小（ClientPrefs.perfectWindow，默认 15ms）
		var perfectRating:Rating = new Rating('perfect');
		perfectRating.score = 500;
		// v344：Perfect 的弹图暂时借用 sick 的贴图（assets/shared/images/sick.png / sick-pixel.png）。
		// 只改显示图，判定窗口、分数、喷溅、统计全都不变。
		// 换成自己的 perfect 贴图后，把这行删掉（或改成 'perfect'）就恢复 perfect.png。
		perfectRating.image = 'sick';
		var ratingsData:Array<Rating> = [perfectRating, new Rating('sick')]; //highest rating goes first

		var rating:Rating = new Rating('good');
		rating.ratingMod = 0.67;
		rating.score = 200;
		rating.noteSplash = false;
		ratingsData.push(rating);

		var rating:Rating = new Rating('bad');
		rating.ratingMod = 0.34;
		rating.score = 100;
		rating.noteSplash = false;
		ratingsData.push(rating);

		var rating:Rating = new Rating('shit');
		rating.ratingMod = 0;
		rating.score = 50;
		rating.noteSplash = false;
		ratingsData.push(rating);
		return ratingsData;
	}
}
