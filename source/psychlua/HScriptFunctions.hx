package psychlua;

import flixel.util.FlxColor;

/**
 * S4 兼容层：Psych 0.7.3 的 HScript 体系 Lua 函数。
 *
 * 0.7.3 用 SScript（支持 import / 类型 / 包），JSE 用裸 hscript（hscript.Parser + Interp）。
 * 两者语法能力有差距，但下面这 10 个函数的语义可以对齐：
 *   setVar / getVar                        —— 全局变量，落 PlayState.instance.variables
 *   isRunning / addHScript / removeHScript —— .hx 脚本生命周期
 *   getGlobals                             —— 脚本全局名列表
 *   callMethod / callMethodFromClass       —— 在 PlayState / 静态类上调用方法
 *   createInstance / instanceArg           —— 反射建实例 + inst 占位符
 */
class HScriptFunctions
{
	static inline var INSTANCE_STR:String = 'inst';

	public static function implement(funk:FunkinLua)
	{
		#if LUA_ALLOWED
		// ---------- 全局变量 ----------
		funk.addLocalCallback("setVar", function(varName:String, value:Dynamic) {
			PlayState.instance.variables.set(varName, value);
			return value;
		});

		funk.addLocalCallback("getVar", function(varName:String) {
			return PlayState.instance.variables.get(varName);
		});

		// ---------- 脚本生命周期 ----------
		funk.addLocalCallback("isRunning", function(scriptName:String) {
			#if HSCRIPT_ALLOWED
			var found:String = findScript(scriptName, '.hx');
			if(found != null)
				for (s in HScriptManager.scripts)
					if(s.origin == found) return true;
			#end
			return false;
		});

		funk.addLocalCallback("addHScript", function(scriptName:String, ?ignoreAlreadyRunning:Bool = false) {
			#if HSCRIPT_ALLOWED
			var found:String = findScript(scriptName, '.hx');
			if(found == null)
			{
				LuaUtils.luaTrace(funk.lua, 'addHScript | Script "' + scriptName + '" doesn\'t exist!', false, false, FlxColor.RED);
				return;
			}

			if(!ignoreAlreadyRunning)
				for (s in HScriptManager.scripts)
					if(s.origin == found)
					{
						LuaUtils.luaTrace(funk.lua, 'addHScript | The script "' + found + '" is already running!');
						return;
					}

			try {
				var script:HScript = new HScript(funk);
				script.origin = found;
				var code:String = sys.io.File.getContent(found);
				script.execute(code, 'onCreate', []);
				HScriptManager.scripts.push(script);
			}
			catch(e:Dynamic) {
				LuaUtils.luaTrace(funk.lua, 'addHScript | Failed to load "' + found + '": ' + e, false, false, FlxColor.RED);
			}
			#else
			LuaUtils.luaTrace(funk.lua, 'addHScript | HScript is not supported on this platform!', false, false, FlxColor.RED);
			#end
		});

		funk.addLocalCallback("removeHScript", function(scriptName:String, ?ignoreAlreadyRunning:Bool = false) {
			#if HSCRIPT_ALLOWED
			var found:String = findScript(scriptName, '.hx');
			if(found != null)
				for (s in HScriptManager.scripts)
					if(s.origin == found)
					{
						s.destroy();
						HScriptManager.scripts.remove(s);
						return true;
					}
			LuaUtils.luaTrace(funk.lua, 'removeHScript | Script "' + scriptName + '" isn\'t running!', false, false, FlxColor.RED);
			#end
			return false;
		});

		funk.addLocalCallback("getGlobals", function(scriptName:String) {
			var out:Dynamic = {};
			#if HSCRIPT_ALLOWED
			var found:String = findScript(scriptName, '.hx');
			if(found != null)
				for (s in HScriptManager.scripts)
					if(s.origin == found)
					{
						var vars:Map<String, Dynamic> = Reflect.field(Reflect.field(s, 'interp'), 'variables');
						if(vars != null) for (k in vars.keys()) Reflect.setField(out, k, true);
					}
			#end
			return out;
		});

		// ---------- 反射调用 ----------
		funk.addLocalCallback("callMethod", function(funcToRun:String, ?args:Array<Dynamic> = null) {
			return callMethodFromObject(PlayState.instance, funcToRun, parseInstances(args));
		});

		funk.addLocalCallback("callMethodFromClass", function(className:String, funcToRun:String, ?args:Array<Dynamic> = null) {
			// [修复] 不能直接用 Type.resolveClass：S3 把类搬进 backend./states. 后，
			// 根包名（PlayState / Conductor / ClientPrefs）会解析成 null，模组传这些名字就崩。
			var cls:Dynamic = FunkinLua.resolvePsychClass(className);
			if(cls == null) cls = Type.resolveEnum(className);
			if(cls == null)
			{
				LuaUtils.luaTrace(funk.lua, 'callMethodFromClass | Class "' + className + '" was not found!', false, false, FlxColor.RED);
				return null;
			}
			return callMethodFromObject(cls, funcToRun, parseInstances(args));
		});

		funk.addLocalCallback("createInstance", function(variableToSave:String, className:String, ?args:Array<Dynamic> = null) {
			if(variableToSave == null) return false;
			variableToSave = variableToSave.trim().split('.').join('');

			if(PlayState.instance.variables.exists(variableToSave))
			{
				LuaUtils.luaTrace(funk.lua, 'createInstance | Variable ' + variableToSave + ' is already being used and cannot be replaced!', false, false, FlxColor.RED);
				return false;
			}

			if(args == null) args = [];
			var myType:Dynamic = FunkinLua.resolvePsychClass(className);
			if(myType == null)
			{
				LuaUtils.luaTrace(funk.lua, 'createInstance | Class "' + className + '" was not found!', false, false, FlxColor.RED);
				return false;
			}

			var obj:Dynamic = Type.createInstance(myType, parseInstances(args));
			if(obj != null) PlayState.instance.variables.set(variableToSave, obj);
			else LuaUtils.luaTrace(funk.lua, 'createInstance | Failed to create ' + variableToSave + ', arguments are possibly wrong.', false, false, FlxColor.RED);
			return obj != null;
		});

		funk.addLocalCallback("instanceArg", function(instanceName:String, ?className:String = null) {
			var retStr:String = INSTANCE_STR + '::' + instanceName;
			if(className != null) retStr += '::' + className;
			return retStr;
		});
		#end
	}

	static function callMethodFromObject(obj:Dynamic, funcToRun:String, ?args:Array<Dynamic>):Dynamic
	{
		if(obj == null || funcToRun == null) return null;
		try {
			var fn:Dynamic = Reflect.field(obj, funcToRun);
			if(fn == null) return null;
			if(args == null) args = [];
			return Reflect.callMethod(obj, fn, args);
		}
		catch(e:Dynamic) return null;
	}

	/** 把 instanceArg() 产生的 'inst::name[::class]' 占位符还原成真实对象 */
	static function parseInstances(args:Array<Dynamic>):Array<Dynamic>
	{
		if(args == null) return [];
		for (i in 0...args.length)
		{
			var myArg:Dynamic = args[i];
			if(!Std.isOfType(myArg, String)) continue;

			var str:String = cast myArg;
			if(str.length <= INSTANCE_STR.length) continue;

			var index:Int = str.indexOf('::');
			if(index < 0) continue;

			var rest:String = str.substring(index + 2);
			var lastIndex:Int = rest.lastIndexOf('::');

			if(lastIndex > -1)
			{
				var objName:String = rest.substring(0, lastIndex);
				var clsName:String = rest.substring(lastIndex + 2);
				var inst:Dynamic = PlayState.instance.variables.get(objName);
				if(inst == null) inst = PlayState.instance;
				var cls:Dynamic = FunkinLua.resolvePsychClass(clsName);
				if(cls != null && Std.isOfType(inst, cls)) args[i] = inst;
				else args[i] = inst;
			}
			else
			{
				var inst:Dynamic = PlayState.instance.variables.get(rest);
				args[i] = (inst != null) ? inst : PlayState.instance;
			}
		}
		return args;
	}

	/** 与 addLuaScript 相同的查找顺序：mods → 相对路径 → preload */
	static function findScript(name:String, ?ext:String = '.hx'):String
	{
		if(name == null) return null;
		var file:String = name;
		if(ext != null && !file.endsWith(ext)) file += ext;

		#if MODS_ALLOWED
		if(FileSystem.exists(Paths.modFolders(file))) return Paths.modFolders(file);
		if(FileSystem.exists(file)) return file;
		#end

		var preload:String = Paths.getPreloadPath(file);
		#if MODS_ALLOWED
		if(FileSystem.exists(preload)) return preload;
		#else
		if(Assets.exists(preload)) return preload;
		#end
		return null;
	}
}
