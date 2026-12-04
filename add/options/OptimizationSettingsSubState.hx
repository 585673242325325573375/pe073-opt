package options;

import backend.Lang;
import backend.ChartCache;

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

		var option:Option = new Option(Lang.t('opt_no_gc'), Lang.t('opt_no_gc_desc'), 'disableGC', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_note_limit'), Lang.t('opt_note_limit_desc'), 'noteLimit', 'float');
		option.displayFormat = Lang.isEn() ? '%v' : '%v 颗';
		option.scrollSpeed = 400.0;
		option.minValue = 0.0;
		option.maxValue = 2000000.0; // 上限放宽到 200 万物量（0 = 不限制）
		option.changeValue = 1.0;
		option.decimals = 0;
		addOption(option);

		var option:Option = new Option(Lang.t('opt_throttle'), Lang.t('opt_throttle_desc'), 'throttleSettle', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_sort_spawn'), Lang.t('opt_sort_spawn_desc'), 'sortSpawnNotes', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_nps'), Lang.t('opt_nps_desc'), 'showNps', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_super'), Lang.t('opt_super_desc'), 'superPerf', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_art_limit'), Lang.t('opt_art_limit_desc'), 'artRateLimit', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_strum_fx'), Lang.t('opt_strum_fx_desc'), 'strumFx', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_char_anim'), Lang.t('opt_char_anim_desc'), 'charAnim', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_stage_json'), Lang.t('opt_stage_json_desc'), 'stageFromJson', 'bool');
		addOption(option);

		var option:Option = new Option(Lang.t('opt_combo_opp'), Lang.t('opt_combo_opp_desc'), 'comboWithOpponent', 'bool');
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
