package;

#if PE073_SHELLS
/**
	0.7.3 兼容壳的强制编译入口。
	默认构建不引用这些类，它们保持"存在但不可达"的状态（不影响 JSE 本体）。
	加 `-D PE073_SHELLS` 后本文件会引用全部壳类，强制 Haxe 把它们一起编译，
	用来检查壳本身有没有语法/依赖错误。

	注意：`unused/Snd.hx` 与 `unused/SndTV.hx` 依赖 faxe / h2d 两个本工程不存在的库，
	故意不列入，保持"只存在不编译"。
**/
class PE073Shells
{
	public static function list():Array<Class<Dynamic>>
	{
		return [
			backend.Difficulty,
			backend.Discord,
			backend.Mods,
			backend.animation.PsychAnimationController,
			objects.Bar,
			options.ModSettingsSubState,
			shaders.BlendModeEffect,
			shaders.OverlayShader,
			psychlua.CallbackHandler,
			psychlua.DeprecatedFunctions,
			psychlua.ExtraFunctions,
			psychlua.FlxAnimateFunctions,
			psychlua.LuaUtils,
			psychlua.ModchartAnimateSprite,
			psychlua.ReflectionFunctions,
			psychlua.ShaderFunctions,
			psychlua.TextFunctions,
			ButtonRemapSubstate,
			GitarooPause,
			PE073Mods
		];
	}
}
#end
