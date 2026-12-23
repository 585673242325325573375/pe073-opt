package backend;

#if sys
import sys.io.File;
#end

/**
 * 临时诊断工具（排查用，稳定后可删）
 *
 * 把关键运行时状态写到 exe 同目录的 jse_diag.log。
 * release 版 trace 看不到输出，所以走文件。
 * 每次启动会清空重写，避免日志无限增长。
 */
class Diag
{
	static var started:Bool = false;

	public static function log(msg:String):Void
	{
		#if sys
		try
		{
			var f = File.append('jse_diag.log', false);
			if (!started) {
				f.writeString('=== JSE 诊断日志 ' + Date.now().toString() + ' ===\n');
				started = true;
			}
			f.writeString('[' + Date.now().toString() + '] ' + msg + '\n');
			f.close();
		}
		catch (e:Dynamic) {}
		#end
	}
}
