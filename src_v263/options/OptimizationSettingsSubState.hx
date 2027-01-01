package options;

import backend.Lang;
import backend.ChartCache;
import backend.MultiK;

/**
 * 优化设置页（从 H-Slice 的 OptimizeSettingsSubState 移植的精简版）
 * 只保留在 0.7.3 上不需要重写 note 生成系统就能生效的项。
 */
class OptimizationSettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Lang.t('opt_title');
		rpcTitle = 'Optimization Settings Menu';

		var option:Option = new Option(Lang.t('opt_language'), Lang.t('opt_language_desc'), 'lang', 'string', ['中文', 'English']);
		addOption(option);

		var option:Option = new Option(Lang.t('opt_cache'), Lang.t('opt_cache_desc'), 'cacheCharts', 'bool');
		addOption(option);

		var labels:Array<String> = ChartCache.allLabels();
		if (labels.length < 1) labels.push('auto');
		var option:Option = new Option(Lang.t('opt_cache_label'), Lang.t('opt_cache_label_desc'), 'cacheLabel', 'string', labels);
		addOption(option);

		// v319：多 K 模式开关（关 = 完全按老样子；开 = 走多 K 通道）
		var option:Option = new Option(Lang.t('opt_multik'), Lang.t('opt_multik_desc'), 'multiK', 'bool');
		option.onChange = function()
		{
			if (!ClientPrefs.data.multiK) return;
			// 多 K 只走 json 通道：HCC 缓存（pack 只压了 2bit lane）与超级性能模式一起关掉
			ClientPrefs.data.cacheCharts = false;
			ClientPrefs.data.superPerf = false;
		};
		addOption(option);

		// v321：多 K 键位方案（只有 n > 4 才生效，4 列永远走原版键位）
		var option:Option = new Option(Lang.t('opt_multik_scheme'), Lang.t('opt_multik_scheme_desc'), 'multiKScheme', 'string', MultiK.schemeNames());
		addOption(option);

		var option:Option = new Option(Lang.t('opt_no_gc'), Lang.t('opt_no_gc_desc'), 'disableGC', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_note_limit'), Lang.t('opt_note_limit_desc'), 'noteLimit', 'float');
		option.displayFormat = Lang.isEn() ? '%v Notes' : '%v 颗';
		option.scrollSpeed = 400.0;
		option.minValue = 0.0;
		option.maxValue = 2000000.0; // 上限放宽到 200 万物量（0 = 不限制）
		option.changeValue = 1.0;
		option.decimals = 0;
		addOption(option);

		var option:Option = new Option(Lang.t('opt_jump_read'), Lang.t('opt_jump_read_desc'), 'jumpRead', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_jump_budget'), Lang.t('opt_jump_budget_desc'), 'jumpBudget', 'float');
		option.displayFormat = Lang.isEn() ? '%v' : '%v 颗/帧';
		option.scrollSpeed = 6000.0;
		option.minValue = 0.0;
		option.maxValue = 200000000.0; // v205：200 万 → 2 亿
		option.changeValue = 10000.0;
		option.decimals = 0;
		addOption(option);

		var option:Option = new Option(Lang.t('opt_sp_better_swallow_sp'), Lang.t('opt_sp_better_swallow_sp_desc'), 'spBetterSwallowSp', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_jump_split'), Lang.t('opt_jump_split_desc'), 'jumpSplit', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_sp_te_draw'), Lang.t('opt_sp_te_draw_desc'), 'spTeDraw', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_horizon'), Lang.t('opt_horizon_desc'), 'spHorizon', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_horizon_ms'), Lang.t('opt_horizon_ms_desc'), 'spHorizonMs', 'float');
		option.displayFormat = Lang.isEn() ? '%v ms' : '%v 毫秒';
		option.scrollSpeed = 200.0;
		option.minValue = 0.0;
		option.maxValue = 2000.0;
		option.changeValue = 10.0;
		option.decimals = 0;
		addOption(option);

		var option:Option = new Option(Lang.t('opt_throttle'), Lang.t('opt_throttle_desc'), 'throttleSettle', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_sort_spawn'), Lang.t('opt_sort_spawn_desc'), 'sortSpawnNotes', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_nps'), Lang.t('opt_nps_desc'), 'showNps', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_hud_batch'), Lang.t('opt_hud_batch_desc'), 'hudCountBatch', 'float');
		option.displayFormat = Lang.isEn() ? '%v /frame' : '%v 颗/帧';
		option.scrollSpeed = 50000.0;
		option.minValue = 50000.0;
		option.maxValue = 500000000.0;
		option.changeValue = 10000.0;
		option.decimals = 0;
		addOption(option);

		var option:Option = new Option(Lang.t('opt_super'), Lang.t('opt_super_desc'), 'superPerf', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_skip_trap'), Lang.t('opt_skip_trap_desc'), 'skipTrapNotes', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_art_limit'), Lang.t('opt_art_limit_desc'), 'artRateLimit', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_strum_fx'), Lang.t('opt_strum_fx_desc'), 'strumFx', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_sp_splash_fx'), Lang.t('opt_sp_splash_fx_desc'), 'spSplashFx', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_char_anim'), Lang.t('opt_char_anim_desc'), 'charAnim', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_stage_json'), Lang.t('opt_stage_json_desc'), 'stageFromJson', 'bool');
		addOption(option);

		// 「连击改为总和物量」（comboWithOpponent）已移到 Visuals and UI

		var option:Option = new Option(Lang.isEn() ? 'Chunked chart (v7)' : '分块谱面（v7）',
			Lang.isEn() ? 'Split the chart into blocks: 10M notes/block with HCC cache, 50k without. Data is written as parts (<=1.8GB each) because seek() is 32-bit. Only two blocks stay in memory.'
			: '把谱面切成块：开 hcc 缓存时 1000 万颗/块，关掉时 5 万颗/块；数据按 ≤1.8GB 分卷写盘（seek 是 32 位的）。内存里只留两块。',
			'chunkCache', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.isEn() ? 'Carry holds across blocks' : '跨块长条修复',
			Lang.isEn() ? 'Copies holds that cross a block boundary into the next block (needed when starting mid-chart). Off = saves disk and conversion time, but a cross-boundary hold cannot be rebuilt.'
			: '把跨块边界的长条复制进下一块。关掉能省一点磁盘和转换时间，代价是跨区长条无法被补回。',
			'chunkCarry', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_diag_clusters'), Lang.t('opt_diag_clusters_desc'), 'diagClusters', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_hide_overlap'), Lang.t('opt_hide_overlap_desc'), 'hideOverlapped', 'float');
		option.displayFormat = '%v px';
		option.scrollSpeed = 10.0;
		option.minValue = 0.0;
		option.maxValue = 50.0;
		option.changeValue = 1.0;
		option.decimals = 0;
		addOption(option);

		super();
	}
}
