package psychlua;

import flixel.util.FlxColor;

/**
 * 0.7.3 补漏：ExtraFunctions 里剩下的 addInstance。
 *
 * 用法：先用 createInstance 造对象存进全局变量，再用 addInstance 把它挂进场景。
 *   createInstance('mySpr', 'FlxSprite', [100, 200])
 *   addInstance('mySpr')          -- 挂到角色下层
 *   addInstance('mySpr', true)    -- 挂到最上层
 */
class ExtraFunctions
{
	public static function implement(funk:FunkinLua)
	{
		#if LUA_ALLOWED
		funk.addLocalCallback("addInstance", function(objectName:String, ?inFront:Bool = false) {
			if(objectName == null || !PlayState.instance.variables.exists(objectName))
			{
				LuaUtils.luaTrace(funk.lua, 'addInstance | Can\'t add what doesn\'t exist~ (' + objectName + ')', false, false, FlxColor.RED);
				return false;
			}

			var obj:Dynamic = PlayState.instance.variables.get(objectName);
			if(obj == null) return false;

			try {
				if(inFront)
					PlayState.instance.add(obj);
				else if(!PlayState.instance.isDead)
					PlayState.instance.insert(PlayState.instance.members.indexOf(PlayState.instance.gfGroup), obj);
				else if(GameOverSubstate.instance != null)
					GameOverSubstate.instance.insert(GameOverSubstate.instance.members.indexOf(GameOverSubstate.instance.boyfriend), obj);
				return true;
			}
			catch(e:Dynamic) {
				LuaUtils.luaTrace(funk.lua, 'addInstance | Failed: ' + e, false, false, FlxColor.RED);
				return false;
			}
		});
		#end
	}
}
