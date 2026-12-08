package funkin.vis.dsp;

/**
 * 占位实现：funkin.vis 库在 lib.haxe.org 与 GitHub 均已下架。
 * 仅提供 H-Slice 用到的 API 面，频谱返回全 0（可视化条不动），不影响编译与其余逻辑。
 */
class SpectralAnalyzer
{
	public var fftN:Int = 512;
	public var numBars(default, null):Int = 5;

	var empty:Array<Float>;

	public function new(?source:Dynamic, ?bars:Int = 5, ?smoothing:Float = 0.15)
	{
		if (bars != null) numBars = bars;
		empty = [];
		for (i in 0...numBars) empty.push(0.0);
	}

	public function getLevels(?levels:Array<Float>):Array<Float>
	{
		if (levels == null || levels.length != numBars) return empty.copy();
		for (i in 0...levels.length) levels[i] = 0.0;
		return levels;
	}
}
