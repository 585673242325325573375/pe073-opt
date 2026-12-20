package;

#if (LUA_ALLOWED && PE073_SHELLS)
import llua.State;
import llua.Lua;

/**
	Psych 0.7.3 的 Lua API 兼容白名单。

	背景：JSE 1.47 已经注册了 256 个 Lua 函数，Psych 0.7.3 有 218 个，两者差集是 21 个
	（FlxAnimate 系列、反射调用系列、文本尺寸系列、音高系列等）。
	本类只放行这 21 个，壳文件里其它的 add_callback 一律静默丢弃，
	保证永远不会覆盖 JSE 自己的实现。

	启用方式：编译时加 `-D PE073_SHELLS`。
**/
class PE073Compat
{
	public static var whitelist:Map<String, Bool> = [
		'FlxColor' => true,
		'addAnimationBySymbol' => true,
		'addAnimationBySymbolIndices' => true,
		'addHScript' => true,
		'addInstance' => true,
		'callMethod' => true,
		'callMethodFromClass' => true,
		'createInstance' => true,
		'eraseSaveData' => true,
		'getModSetting' => true,
		'getColorFromName' => true,
		'getColorFromString' => true,
		'getSoundPitch' => true,
		'insertToCustomSubstate' => true,
		'instanceArg' => true,
		'loadAnimateAtlas' => true,
		'makeFlxAnimateSprite' => true,
		'removeHScript' => true,
		'setSoundPitch' => true,
		'setTextAutoSize' => true,
		'setTextHeight' => true,
		'startTween' => true
	];

	public static var registered:Array<String> = [];
	public static var skipped:Array<String> = [];

	public static function add(lua:State, name:String, fn:Dynamic):Void
	{
		if (!whitelist.exists(name))
		{
			if (!skipped.contains(name)) skipped.push(name);
			return;
		}
		Lua_helper.add_callback(lua, name, fn);
		if (!registered.contains(name)) registered.push(name);
	}

	public static function report():String
		{
			return 'PE073Compat: 已接 ' + registered.length + ' / 白名单 ' + whitelist.keys().count()
				+ '，丢弃 ' + skipped.length + ' 个 JSE 已有函数';
		}
}
#end
