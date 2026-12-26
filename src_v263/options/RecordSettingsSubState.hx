package options;

import backend.Lang;

/**
 * 录制模式设置页（v208）
 *
 * 从渲染模式整页照搬，去掉两样：
 *   1. 渲染帧率 —— 实时录制跟着游戏实际帧率走，没有「输出帧率」这个概念；
 *   2. 解除帧率上限 —— 解除之后游戏会跑得比实时快，录出来就成了快放。
 * 剩下八项全部真实生效。
 */
class RecordSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Record mode';
		rpcTitle = 'Record Mode Settings Menu';

		var option:Option = new Option(Lang.t('opt_record_mode'), Lang.t('opt_record_mode_desc'), 'recordMode', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_record_audio'), Lang.t('opt_record_audio_desc'), 'recordAudio', 'bool');
		addOption(option);

		// v291：渲染完成后离线合音轨（渲染过程仍然静音）
		var option:Option = new Option(Lang.t('opt_render_audio'), Lang.t('opt_render_audio_desc'), 'renderAudio', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_record_bitrate'), Lang.t('opt_record_bitrate_desc'), 'renderBitrate', 'float');
		option.minValue = 1.0;
		option.maxValue = 100.0;
		option.scrollSpeed = 5;
		option.changeValue = 0.01;
		option.decimals = 2;
		option.displayFormat = '%v Mbps';
		addOption(option);

		var option:Option = new Option(Lang.t('opt_record_encoder'), Lang.t('opt_record_encoder_desc'), 'vidEncoder', 'string',
			['libx264', 'libx264rgb', 'libx265', 'libxvid', 'libsvtav1', 'mpeg2video']);
		addOption(option);

		var option:Option = new Option(Lang.t('opt_record_path'), Lang.t('opt_record_path_desc'), 'renderPath', 'string', ['assets/gameRenders/']);
		addOption(option);

		var option:Option = new Option(Lang.t('opt_record_classic'), Lang.t('opt_record_classic_desc'), 'oldFFmpegMode', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_record_lossless'), Lang.t('opt_record_lossless_desc'), 'lossless', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_record_quality'), Lang.t('opt_record_quality_desc'), 'quality', 'int');
		option.minValue = 1;
		option.maxValue = 100;
		option.scrollSpeed = 30;
		option.changeValue = 1;
		option.decimals = 0;
		addOption(option);

		var option:Option = new Option(Lang.t('opt_record_gc'), Lang.t('opt_record_gc_desc'), 'renderGCRate', 'float');
		option.minValue = 0;
		option.maxValue = 60.0;
		option.scrollSpeed = 3;
		option.changeValue = 0.1;
		option.decimals = 1;
		option.displayFormat = '%vs';
		addOption(option);

		super();
	}
}