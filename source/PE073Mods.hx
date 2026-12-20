package;

#if (LUA_ALLOWED && PE073_SHELLS)
import llua.State;
import llua.Lua;

/**
	Psych 0.7.3 的模组设置系统兼容层。

	0.7.3 的 mod 可以在 `mods/<名字>/data/settings.json` 里声明设置项，
	Lua 脚本用 `getModSetting('saveTag')` 读取当前值（默认值来自该 json，
	用户改过的值存在 `FlxG.save.data.modSettings`）。

	JSE 1.47 没有这套机制，这里把 0.7.3 的 `LuaUtils.getModSetting` 接进 Lua。
**/
class PE073Mods
{
	public static function implement(funk:FunkinLua):Void
	{
		var lua:State = funk.lua;
		if (lua == null) return;

		PE073Compat.add(lua, 'getModSetting', function(saveTag:String, ?modName:String = null)
		{
			if (modName == null || modName.length < 1) modName = Paths.currentModDirectory;
			if (modName == null || modName.length < 1) return null;
			return psychlua.LuaUtils.getModSetting(saveTag, modName);
		});
	}

	/** 给 HScript 侧的 getModSetting 用（0.7.3 的 HScript 也暴露这个函数）。 */
	public static function getModSetting(saveTag:String, ?modName:String = null):Dynamic
	{
		if (modName == null || modName.length < 1) modName = Paths.currentModDirectory;
		if (modName == null || modName.length < 1) return null;
		return psychlua.LuaUtils.getModSetting(saveTag, modName);
	}
}
#end
