package options;

import backend.Lang;

/**
 * 渲染模式设置页（从 JSE / JS Engine 的 Game Renderer 页整页搬过来）
 *
 * 注意：这一版只搬设置项，**没有任何实际功能**。
 * 打开渲染模式开关不会录屏、不会生成视频、也不会改变帧率；
 * 所有字段都会正常存进存档，等渲染器实现后直接接上即可。
 */
class RenderSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = 'Rendering mode';
		rpcTitle = 'Rendering Mode Settings Menu';

		var option:Option = new Option('Rendering Mode',
			'If checked, the next song you play is rendered frame by frame into an MP4 instead of being played with audio. Requires ffmpeg.exe next to the game executable.',
			'ffmpegMode', 'bool');
		addOption(option);

		// 渲染的帧率：与「游戏最大帧率」完全是两个东西
		var option:Option = new Option('Rendering Framerate',
			'The framerate of the output video.\nThis is NOT the game framerate: raising the game max framerate only makes rendering faster, it never changes the video framerate.',
			'targetFPS', 'float');
		option.minValue = 20;
		option.maxValue = 1200;
		option.scrollSpeed = 150;
		option.changeValue = 1;
		option.decimals = 0;
		option.displayFormat = '%v FPS';
		addOption(option);

		var option:Option = new Option('Unlock Framerate',
			'If checked, the framerate is uncapped while rendering, so frames are produced as fast as the machine can.',
			'unlockFPS', 'bool');
		addOption(option);

		var option:Option = new Option('Video Bitrate',
			'Bitrate of the output video.',
			'renderBitrate', 'float');
		option.minValue = 1.0;
		option.maxValue = 100.0;
		option.scrollSpeed = 5;
		option.changeValue = 0.01;
		option.decimals = 2;
		option.displayFormat = '%v Mbps';
		addOption(option);

		var option:Option = new Option('Video Encoder',
			'Which video encoder to use. They differ in speed and quality.',
			'vidEncoder', 'string', ['libx264', 'libx264rgb', 'libx265', 'libxvid', 'libsvtav1', 'mpeg2video']);
		addOption(option);

		var option:Option = new Option('Output Path',
			'Where the finished video is placed. Changing this is not available yet.',
			'renderPath', 'string', ['assets/gameRenders/']);
		addOption(option);

		var option:Option = new Option('Classic Rendering Mode',
			'If checked, frames are saved as image files instead of being piped into the encoder.',
			'oldFFmpegMode', 'bool');
		addOption(option);

		var option:Option = new Option('Lossless Screenshots',
			'Classic mode only: save frames as PNG instead of JPEG.',
			'lossless', 'bool');
		addOption(option);

		var option:Option = new Option('JPEG Quality',
			'Classic mode only: JPEG quality of the saved frames.',
			'quality', 'int');
		option.minValue = 1;
		option.maxValue = 100;
		option.scrollSpeed = 30;
		option.changeValue = 1;
		option.decimals = 0;
		addOption(option);

		var option:Option = new Option('Garbage Collection Rate',
			'While rendering, force a garbage collection every N seconds. 0 = never.',
			'renderGCRate', 'float');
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