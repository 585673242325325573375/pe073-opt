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
