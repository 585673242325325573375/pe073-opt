package backend;

#if sys
import sys.FileSystem;
import sys.io.File;
#end

/**
 * 模组引擎版本的自动探测（JSE 版）。
 *
 * 设计原则（照 SeiunEngine 的 CompatDetect）：**宁可说"不知道"，也不猜错**。
 * 下面每条证据都在 Psych Engine 0.7.3 / 1.0.4 两份源码树里逐条核对过，
 * 并且先剥掉注释与字符串再匹配 —— 注释里提到某个函数名不算证据。
 *
 *   证据                                    约束
 *   ─────────────────────────────────────────────────────────────
 *   谱面 format 以 psych_v1 开头             = 1.0.4 / Native
 *   Lua 调用 1.0.4 才注册的回调              = Native
 *   Lua 调用 0.7.3 才注册的回调              >= 0.7.3
 *   模组里存在 .hx / .hscript 脚本            >= 0.7.3
 *   血条 healthBar 用 0.7.3+ 的成员          >= 0.7.3
 *   血条 healthBar 用 0.6.3 的 FlxBar 成员   = 0.7.3（老模组按 0.7.3 跑最稳）
 *   Lua 调用 1.0.4 已删除的回调              = 0.7.3
 *
 * 解析规则：所有证据换算成 [minV, maxV] 约束求交集，取交集里**最低**的版本；
 * 交集为空 = 证据互相矛盾，不猜，报冲突并回落到手动设置。
 *
 * 时机：切模组时算一次模组级结果；进曲时叠加谱面证据；回放播放时再叠加录制版本。
 * 结果只存内存，按模组文件夹缓存，永不写存档。
 */
class CompatDetect
{
	public static inline var V073:Int = 0;
	public static inline var VNATIVE:Int = 1;

	public static final VERSIONS:Array<String> = [CompatEngine.PE_073, CompatEngine.NATIVE];

	/** 只有 1.0.4 注册的 Lua 回调（0.7.3 树里查不到）。 */
	static final API_104:Array<String> = [
		'setCameraScroll', 'getTranslationPhrase', 'loadMultipleFrames',
		'updateScoreText', 'addCameraFollowPoint', 'getFileTranslation'
	];

	/** 0.7.3 与 1.0.4 注册、0.6.3 没有的 Lua 回调。 */
	static final API_073:Array<String> = [
		'startTween', 'setTextAutoSize', 'getColorFromName', 'addAnimationBySymbol',
		'getSoundPitch', 'setTextHeight', 'createInstance', 'unlockAchievement'
	];

	/** 0.6.3 与 0.7.3 注册、1.0.4 已删除的 Lua 回调。 */
	static final API_LE073:Array<String> = [
		'getHits', 'getScore', 'setGlobalFromScript'
	];

	/** 0.7.3 / 1.0.4 的 objects.Bar 成员（0.6.3 的 FlxBar 没有）。 */
	static final BAR_073:Array<String> = [
		'leftBar', 'rightBar', 'bg', 'bounds', 'barCenter', 'leftToRight',
		'setColors', 'setBounds', 'regenerateClips', 'valueFunction', 'enabled', 'barOffset'
	];

	/** 只在 0.6.3 的 FlxBar 上存在、0.7.3 的 Bar 里已经没有的成员。 */
	static final BAR_063:Array<String> = [
		'numDivisions', 'createFilledBar', 'createColoredFilledBar', 'createColoredEmptyBar',
		'createGradientBar', 'createImageBar', 'setRange', 'setCallbacks',
		'fillDirection', 'parentVariable', 'frontFrames', 'backFrames',
		'killOnEmpty', 'fixedPosition', 'pxPerPercent', 'pct'
	];

	// ── 扫描预算（防止巨无霸模组加载时卡住） ──
	static inline var MAX_FILES:Int = 260;
	static inline var MAX_DEPTH:Int = 3;
	static inline var MAX_FILE_BYTES:Int = 384 * 1024;
	static inline var MAX_TOTAL_BYTES:Int = 6 * 1024 * 1024;

	static final SCRIPT_EXTS:Array<String> = ['.lua', '.hx', '.hscript', '.hsc', '.hxs'];

	/** 纯资源目录：整棵跳过，省掉数千次 stat。 */
	static final SKIP_DIRS:Array<String> = [
		'images', 'sounds', 'music', 'songs', 'fonts', 'videos', 'shaders',
		'characters', 'screenshots', 'licenses', 'achievements', 'save', '.git'
	];

	public static var modVerdict(get, never):Verdict;
	public static var modFolder(default, null):String = '';

	static var _verdict:Verdict = null;
	static var _cache:Map<String, Verdict> = new Map();
	static var _songConflict:Bool = false;
	static var _scanTruncated:Bool = false;
	static var _files:Int = 0;
	static var _bytes:Int = 0;

	static function get_modVerdict():Verdict return _verdict;

	public static function getSongConflict():Bool return _songConflict;

	/**
	 * 切换/进入模组时调用：算一次模组级结果并把它送进 CompatEngine 的上下文槽。
	 * folder 为空 = 原版（清掉模组上下文）。
	 */
	public static function enterMod(folder:String):Void
	{
		if (folder == null) folder = '';
		_songConflict = false;
		if (folder.length == 0)
		{
			modFolder = '';
			_verdict = null;
			CompatEngine.clearContext(CompatEngine.CTX_MOD);
			return;
		}

		var cached:Verdict = _cache.get(folder);
		if (cached == null)
		{
			cached = scanMod(folder);
			if (cached == null)
			{
				// 模组路径还没解析出来（切模组时 currentModDirectory 可能仍是旧的）。
				// 不缓存也不认这个结果，留到进曲时重算。
				modFolder = '';
				_verdict = null;
				CompatEngine.clearContext(CompatEngine.CTX_MOD);
				return;
			}
			_cache.set(folder, cached);
		}
		modFolder = folder;
		_verdict = cached;

		if (cached.hasEvidence && !cached.conflict())
			CompatEngine.setContext(VERSIONS[cached.value()], 'mod', CompatEngine.CTX_MOD);
		else
			CompatEngine.clearContext(CompatEngine.CTX_MOD);
	}

	/** 当前选中的模组换了（或还没算过）就补算一次；进曲前调用。 */
	public static function ensureMod():Void
	{
		var folder:String = Mods.currentModDirectory;
		if (folder == null) folder = '';
		if (folder != modFolder) enterMod(folder);
	}

	/**
	 * 进曲时叠加谱面证据（format 字段）。
	 * @param song PlayState.SONG（用反射读 format，避免类型耦合）
	 */
	public static function enterSong(song:Dynamic):Void
	{
		_songConflict = false;
		if (song == null)
		{
			CompatEngine.clearContext(CompatEngine.CTX_SONG);
			return;
		}

		var fmt:Dynamic = Reflect.field(song, 'format');
		if (fmt == null) fmt = Reflect.field(song, 'songFormat');
		var s:String = Std.string(fmt);
		if (s == null) s = '';
		s = s.toLowerCase();

		if (s.indexOf('psych_v1') == 0 || s.indexOf('psychv1') == 0)
			CompatEngine.setContext(CompatEngine.PE_104, 'song', CompatEngine.CTX_SONG);
		else
			CompatEngine.clearContext(CompatEngine.CTX_SONG);
	}

	/** 清掉所有模组级缓存（模组重新扫描/热重载时用）。 */
	public static function reset():Void
	{
		_cache.clear();
		_verdict = null;
		modFolder = '';
		_songConflict = false;
		CompatEngine.clearContext(CompatEngine.CTX_MOD);
		CompatEngine.clearContext(CompatEngine.CTX_SONG);
	}

	/** 描述探测结果，用于日志。 */
	public static function describe(v:Verdict):String
	{
		if (v == null) return 'none';
		if (!v.hasEvidence) return 'no evidence -> 回落到手动设置';
		if (v.conflict()) return 'conflict -> 证据矛盾，回落到手动设置';
		return VERSIONS[v.value()] + (v.truncated ? '（扫描被预算截断）' : '');
	}

	// ======================================================================
	// 扫描
	// ======================================================================

	static function scanMod(folder:String):Verdict
	{
		#if sys
		var root:String = Paths.mods(folder);
		if (root == null || !FileSystem.exists(root) || !FileSystem.isDirectory(root))
			return null;

		var v:Verdict = new Verdict();
		_files = 0;
		_bytes = 0;
		_scanTruncated = false;
		walk(root, 0, v);
		v.truncated = _scanTruncated;
		return v;
		#else
		return null;
		#end
	}

	#if sys
	static function walk(dir:String, depth:Int, v:Verdict):Void
	{
		if (_scanTruncated || depth > MAX_DEPTH) return;

		var entries:Array<String>;
		try entries = FileSystem.readDirectory(dir) catch (e:Dynamic) return;

		for (name in entries)
		{
			if (_scanTruncated) return;
			if (_files >= MAX_FILES || _bytes >= MAX_TOTAL_BYTES)
			{
				_scanTruncated = true;
				return;
			}

			var full:String = dir + '/' + name;
			var isDir:Bool = false;
			try isDir = FileSystem.isDirectory(full) catch (e:Dynamic) continue;

			if (isDir)
			{
				if (SKIP_DIRS.contains(name.toLowerCase())) continue;
				walk(full, depth + 1, v);
				continue;
			}

			var lower:String = name.toLowerCase();
			var isScript:Bool = false;
			for (ext in SCRIPT_EXTS)
			{
				if (lower.length > ext.length && lower.substr(lower.length - ext.length) == ext)
				{
					isScript = true;
					break;
				}
			}
			if (!isScript) continue;

			// .hx / .hscript 本身就是 0.7.3 才支持的脚本形态
			if (lower.substr(lower.length - 3) != '.lua')
				v.need(V073);

			var size:Int = 0;
			try size = FileSystem.stat(full).size catch (e:Dynamic) size = 0;
			if (size <= 0 || size > MAX_FILE_BYTES) continue;

			var content:String = '';
			try content = File.getContent(full) catch (e:Dynamic) continue;

			_files++;
			_bytes += size;

			var code:String = stripCommentsAndStrings(content);
			matchCode(code, v);
		}
	}

	/**
	 * 把注释与字符串内容清空，只留可执行代码。
	 * 目的：注释里写 "startTween" 或字符串里含 API 名都不该算证据。
	 */
	static function stripCommentsAndStrings(src:String):String
	{
		var out:StringBuf = new StringBuf();
		var i:Int = 0;
		var n:Int = src.length;

		while (i < n)
		{
			var c:String = src.charAt(i);

			// 行注释
			if (c == '-' && i + 1 < n && src.charAt(i + 1) == '-')
			{
				i += 2;
				// 块注释 --[[ ... ]] / --[==[ ... ]==]
				var eq:Int = 0;
				var j:Int = i;
				while (j < n && src.charAt(j) == '=') { eq++; j++; }
				if (j < n && src.charAt(j) == '[')
				{
					var closer:String = ']';
					for (k in 0...eq) closer += '=';
					closer += ']';
					var endPos:Int = src.indexOf(closer, j + 1);
					i = (endPos < 0) ? n : endPos + closer.length;
				}
				else
				{
					var nl:Int = src.indexOf('\n', i);
					i = (nl < 0) ? n : nl;
				}
				out.add(' ');
				continue;
			}

			// 块注释 /* ... */
			if (c == '/' && i + 1 < n && src.charAt(i + 1) == '*')
			{
				var endPos:Int = src.indexOf('*/', i + 2);
				i = (endPos < 0) ? n : endPos + 2;
				out.add(' ');
				continue;
			}

			// 行注释 //
			if (c == '/' && i + 1 < n && src.charAt(i + 1) == '/')
			{
				var nl:Int = src.indexOf('\n', i);
				i = (nl < 0) ? n : nl;
				out.add(' ');
				continue;
			}

			// 字符串：双引号 / 单引号 / 反引号
			if (c == '"' || c == '\'' || c == '`')
			{
				var quote:String = c;
				i++;
				while (i < n)
				{
					var d:String = src.charAt(i);
					if (d == '\\') { i += 2; continue; }
					if (d == quote) { i++; break; }
					if (d == '\n') break;
					i++;
				}
				out.add('""');
				continue;
			}

			out.add(c);
			i++;
		}
		return out.toString();
	}

	/** 在剥净的代码里找证据。 */
	static function matchCode(code:String, v:Verdict):Void
	{
		// 0.7.3 就有的 API：只说明"至少 0.7.3"，不排除 Native
		for (api in API_073)
			if (code.indexOf(api) >= 0) v.need(V073);

		// 1.0.4 才有：说明模组是现代格式
		for (api in API_104)
			if (code.indexOf(api) >= 0) v.need(VNATIVE);

		// 1.0.4 已删除：说明模组必须是 0.7.3 及以前
		for (api in API_LE073)
			if (code.indexOf(api) >= 0) v.cap(V073);

		// 血条成员区分 0.6.3 / 0.7.3+
		var bar073:Int = 0;
		for (m in BAR_073)
			if (code.indexOf(m) >= 0) { bar073++; if (bar073 >= 2) break; }
		if (bar073 >= 2) v.need(V073);

		var bar063:Int = 0;
		for (m in BAR_063)
			if (code.indexOf(m) >= 0) { bar063++; if (bar063 >= 2) break; }
		if (bar063 >= 2) v.cap(V073);
	}
	#end
}

/**
 * 探测结果：minV/maxV 是版本约束区间，value() 取得出的最低版本。
 * （Haxe 不支持嵌套类，所以放在模块顶层。）
 */
class Verdict
{
	public var minV:Int = CompatDetect.V073;
	public var maxV:Int = CompatDetect.VNATIVE;
	public var hasEvidence:Bool = false;
	public var truncated:Bool = false;

	public function new() {}

	public inline function need(v:Int):Void
	{
		hasEvidence = true;
		if (v > minV) minV = v;
	}

	public inline function cap(v:Int):Void
	{
		hasEvidence = true;
		if (v < maxV) maxV = v;
	}

	public inline function conflict():Bool
	{
		return minV > maxV;
	}

	public inline function value():Int
	{
		return minV > maxV ? CompatDetect.V073 : minV;
	}
}
