package backend;

/**
 * 0.7.3 兼容层：Psych 0.7.3 的 backend.Difficulty。
 * JSE 用 CoolUtil.difficulties + PlayState.storyDifficulty(Int) 表示难度，
 * 这里做映射，让写 `Difficulty.getString()` / `Difficulty.list` 的老模组能跑。
 */
@:keep
class Difficulty
{
	public static var defaultList(default, never):Array<String> = ['Easy', 'Normal', 'Hard'];
	public static var defaultDifficulty(get, never):String;
	public static var list:Array<String> = [];

	static function get_defaultDifficulty():String
		return CoolUtil.defaultDifficulty;

	inline public static function getFilePath(num:Null<Int> = null)
	{
		if(num == null) num = PlayState.storyDifficulty;

		var fileSuffix:String = (num >= 0 && num < list.length) ? list[num] : '';
		if(fileSuffix != defaultDifficulty && fileSuffix.length > 0)
			fileSuffix = '-' + fileSuffix;
		else
			fileSuffix = '';
		return Paths.formatToSongPath(fileSuffix);
	}

	inline public static function loadFromWeek(week:WeekData = null)
	{
		if(week == null)
		{
			resetList();
			return;
		}

		var diffStr:String = week.difficulties;
		if(diffStr != null && diffStr.length > 0)
		{
			var diffs:Array<String> = diffStr.trim().split(',');
			var i:Int = diffs.length - 1;
			while(i > 0)
			{
				if(diffs[i] != null)
				{
					diffs[i] = diffs[i].trim();
					if(diffs[i].length < 1) diffs.remove(diffs[i]);
				}
				--i;
			}
			if(diffs.length > 0 && diffs[0].length > 0) list = diffs;
		}
		else resetList();
	}

	inline public static function resetList()
		list = defaultList.copy();

	inline public static function copyFrom(diffs:Array<String>)
		list = diffs.copy();

	inline public static function getString(num:Null<Int> = null):String
		return list[num == null ? PlayState.storyDifficulty : num];

	inline public static function getDefault():String
		return defaultDifficulty;
}
