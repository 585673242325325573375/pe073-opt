package;

#if sys
import sys.FileSystem;
import sys.io.File;
#end

/**
 * 启动链日志。
 * 目的：卡死时不用猜，直接看 exe 同目录的 bootlog.txt 就知道停在哪一步。
 * 只在状态切换 / 兜底超时 / 资源降级时写，正常运行不会刷屏。
 */
class BootLog
{
	public static var enabled:Bool = true;
	public static var path:String = 'bootlog.txt';

	static var sessionStarted:Bool = false;

	public static function log(tag:String, msg:String = ''):Void
	{
		#if sys
		if (!enabled) return;
		try
		{
			if (!sessionStarted)
			{
				sessionStarted = true;
				var first = File.append(path, false);
				first.writeString('\n\n================ JSE boot ' + Date.now().toString() + ' ================\n');
				first.close();
			}

			var out = File.append(path, false);
			out.writeString('[' + Date.now().toString() + '] ' + tag + (msg.length > 0 ? ': ' + msg : '') + '\n');
			out.close();
		}
		catch (e:Dynamic) {}
		#end
	}
}