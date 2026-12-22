package psychlua;

/**
 * S4：全局 HScript 实例池。
 *
 * Psych 0.7.3 把 .hx 脚本放在 PlayState.hscriptArray 里统一管理，
 * JSE 只有「每个 FunkinLua 自带一个 interp」的局部 hscript。
 * 这里补一个静态池子，供 addHScript / removeHScript / isRunning / getGlobals 使用。
 */
class HScriptManager
{
	/** 所有通过 addHScript 加载的 .hx 实例 */
	public static var scripts:Array<Dynamic> = [];

	public static function getByOrigin(origin:String):Dynamic
	{
		if(origin == null) return null;
		for (s in scripts)
			if(Reflect.field(s, 'origin') == origin) return s;
		return null;
	}

	public static function clearAll():Void
	{
		for (s in scripts)
		{
			try { Reflect.callMethod(s, Reflect.field(s, 'destroy'), []); }
			catch(e:Dynamic) {}
		}
		scripts = [];
	}
}
