package backend;

/**
 * 垃圾回收控制（从 H-Slice / HRK 的 mikolka.funkin.utils.MemoryUtil 移植）
 *
 * 关键点：必须同时关 cpp.vm.Gc 和 cpp.NativeGc，
 * 前者管 Haxe 对象，后者管 cpp 侧原生内存块（贴图、音频缓冲）。
 * 只关其中一个，看不出效果。
 */
class MemoryUtil
{
	public static var isGcEnabled:Bool = true;

	/**
	 * 重新开启垃圾回收（默认状态）。
	 * @param collectFirst 是否立刻做一次完整回收，退出谱面时建议传 true
	 */
	public static function enable(collectFirst:Bool = false):Void
	{
		#if cpp
		isGcEnabled = true;
		cpp.vm.Gc.enable(true);
		cpp.NativeGc.enable(true);
		if (collectFirst) collect(true);
		#end
	}

	/**
	 * 关闭垃圾回收：不再停顿，但内存只增不减，长时间跑要盯住占用。
	 */
	public static function disable(compactFirst:Bool = false):Void
	{
		#if cpp
		if (compactFirst) compact();
		isGcEnabled = false;
		cpp.vm.Gc.enable(false);
		cpp.NativeGc.enable(false);
		#end
	}

	/**
	 * 手动回收一次。只能在主线程调用。
	 */
	public static function collect(major:Bool = false):Void
	{
		#if cpp
		cpp.vm.Gc.run(major);
		#end
	}

	/**
	 * 当前堆占用（字节）。取 MEM_INFO_CURRENT：含尚未回收的垃圾，
	 * 数字会锯齿跳动，但最接近任务管理器里看到的真实占用；
	 * MEM_INFO_USAGE 是上次回收后的净用量，会明显偏低。
	 */
	public static function usedBytes():Float
	{
		#if cpp
		return cpp.vm.Gc.memInfo64(cpp.vm.Gc.MEM_INFO_CURRENT);
		#else
		return 0.0;
		#end
	}

	/** 540.14MB / 1.14GB 这种显示格式 */
	public static function fmtBytes(bytes:Float):String
	{
		var mb:Float = bytes / 1048576.0;
		if (mb >= 1024.0) return fmt2(mb / 1024.0) + 'GB';
		return fmt2(mb) + 'MB';
	}

	/** 两位小数，不依赖 Float.toFixed（hxcpp 上没有） */
	public static function fmt2(v:Float):String
	{
		if (v < 0) v = 0;
		var scaled:Int = Std.int(v * 100 + 0.5);
		var ip:Int = Std.int(scaled / 100);
		var fp:Int = scaled - ip * 100;
		return ip + '.' + (fp < 10 ? '0' + fp : '' + fp);
	}

	/**
	 * 反复做完整回收，直到单次释放不到 16KB。
	 */
	public static function compact():Void
	{
		#if cpp
		cpp.vm.Gc.compact();
		#end
	}

	/**
	 * 当前 GC 已用字节数。
	 */
	public static function getMemoryUsed():Int
	{
		#if cpp
		return cpp.vm.Gc.memInfo(cpp.vm.Gc.MEM_INFO_USAGE);
		#else
		return openfl.system.System.totalMemory;
		#end
	}

	public static function buildGCInfo():String
	{
		#if cpp
		var s:String = 'HXCPP-Immix:';
		s += '\n- Memory Used: ' + cpp.vm.Gc.memInfo(cpp.vm.Gc.MEM_INFO_USAGE);
		s += '\n- Memory Reserved: ' + cpp.vm.Gc.memInfo(cpp.vm.Gc.MEM_INFO_RESERVED);
		s += '\n- Current Pool: ' + cpp.vm.Gc.memInfo(cpp.vm.Gc.MEM_INFO_CURRENT);
		s += '\n- Large Pool: ' + cpp.vm.Gc.memInfo(cpp.vm.Gc.MEM_INFO_LARGE);
		s += '\n- GC Enabled: ' + isGcEnabled;
		return s;
		#else
		return 'Unknown GC';
		#end
	}
}
