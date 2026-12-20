#if !macro
// Psych 0.7.3 的 psychlua 包原本和 FunkinLua 同包，这里 FunkinLua 在根包，所以要显式引入。
import FunkinLua;
import PlayState;
import Paths;
import ClientPrefs;
import Character;
import Note;
import Conductor;
import CoolUtil;
#if LUA_ALLOWED
import llua.*;
import llua.Lua;
#end
#end
