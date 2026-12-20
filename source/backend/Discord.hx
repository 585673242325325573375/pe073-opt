package backend;

import DiscordClient as RootDiscord;

/**
	0.7.3 兼容壳：`backend.Discord`
	Psych 0.7.3 里这个文件的类叫 `DiscordClient`，会和 JSE 根包的 `DiscordClient` 撞名，
	所以这里保留文件名 `Discord.hx`、类名改成 `Discord`，方法全部转发到根包实现。
	0.7.3 的代码写 `import backend.Discord; Discord.check();` 可以照常工作。
**/
class Discord
{
	public static inline function check():Void
		RootDiscord.check();

	public static inline function prepare():Void
		RootDiscord.prepare();

	public static inline function initialize():Void
		RootDiscord.initialize();

	public static inline function changePresence(?details:String = 'In the Menus', ?state:Null<String>, ?smallImageKey:String,
			?hasStartTimestamp:Bool, ?endTimestamp:Float):Void
		RootDiscord.changePresence(details, state, smallImageKey, hasStartTimestamp, endTimestamp);

	public static inline function updatePresence():Void
		RootDiscord.updatePresence();

	public static inline function resetClientID():Void
		RootDiscord.resetClientID();

	/** 0.7.3 的 mod RPC 覆盖入口；JSE 没有这个概念，这里退化为刷新一次 presence。 */
	public static function loadModRPC(?modName:String):Void
	{
		if (modName != null && modName.length > 0)
			RootDiscord.changePresence(modName);
		else
			RootDiscord.updatePresence();
	}
}
