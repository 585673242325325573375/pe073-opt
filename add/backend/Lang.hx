package backend;

/**
 * 极简双语（中文 / English），只服务本优化包的设置项。
 * 默认中文，设置里把 ClientPrefs.data.lang 改成 'English' 即切换。
 */
class Lang
{
	public static inline function isEn():Bool
	{
		return ClientPrefs.data != null && ClientPrefs.data.lang == 'English';
	}

	public static function t(key:String):String
	{
		var en:Bool = isEn();
		return switch (key)
		{
			case 'opt_title':            en ? 'Optimizations' : '优化设置';
			case 'opt_language':         en ? 'Language' : '语言';
			case 'opt_language_desc':    en ? 'Chinese / English only.' : '仅中文 / English 两种。';
			case 'opt_no_gc':            en ? 'Disable Garbage Collector' : '禁用垃圾回收（提升帧率，占内存）';
			case 'opt_no_gc_desc':
				en ? 'No GC stutter, but memory never goes down. Watch RAM usage on big charts.'
				   : '关掉 GC 停顿，但内存只增不减，大谱面要盯着占用，接近物理内存会闪退。';
			case 'opt_hide_overlap':     en ? 'Invisible overlapped notes:' : '重叠音符隐藏距离：';
			case 'opt_hide_overlap_desc':
				en ? 'Notes closer than this (px) to the nearest note in the same lane are not drawn. 0 = off.'
				   : '同一轨道内距离最近音符小于该像素值的音符不绘制。0 = 关闭。';
			case 'opt_note_limit':       en ? 'On-screen note limit:' : '同屏物量上限：';
			case 'opt_note_limit_desc':
				en ? 'Stop spawning new notes once this many exist at once. 0 = off. Too low makes notes arrive late.'
				   : '同时存在的音符超过这个数就不再生成新的。0 = 关闭。设得太低音符会迟到（明显漏键）。';
			case 'opt_cache_label':      en ? 'Cache profile' : '缓存档案';
			case 'opt_cache_label_desc':
				en ? 'Which saved profile to load for a chart. Empty / auto = default. In-game: F7 save new profile, F8 cycle+reload, F9 rename, Delete remove.'
				   : '进入谱面时优先读取哪份缓存档案。选 auto 或留空即默认。游戏内热键：F7 另存为新档案、F8 循环切换并重载、F9 重命名、Delete 删除当前档案。';
			case 'opt_cache':            en ? 'Chart Cache (low RAM)' : '谱面二进制缓存（省内存）';
			case 'opt_cache_desc':
				en ? 'First run converts the chart to a compact binary (mods/cache/*.hcc), later runs spawn notes lazily. Cuts RAM from 10GB to ~1GB on huge charts.'
				   : '首次进谱会转成紧凑二进制（mods/cache/*.hcc），之后直接读表并按时间窗口懒生成音符。超大谱面内存从 10GB 级降到 1GB 级。';
			case 'opt_diag_clusters':    en ? 'Chord integrity diagnostic' : '和弦完整性诊断';
			case 'opt_diag_clusters_desc':
				en ? 'ON: when a cached chart loads, scan the note table and write diag_clusters.txt (ms-cluster lane occupancy / duplicate lanes). Off by default; costs one extra pass over the table.'
				   : '开：进谱（走缓存）时扫描音符表，写出 diag_clusters.txt（同一毫秒内各 lane 的占用/重复统计）。默认关；开启后进谱会多扫一遍表。';
			case 'opt_throttle':         en ? 'Settle & HUD throttle' : '结算与HUD节流';
			case 'opt_throttle_desc':
				en ? 'ON: rating/HUD refresh at most every 33ms (fastest). OFF: settle every note exactly like vanilla.'
				   : '开：评级与HUD最多每 33ms 刷新一次（最省）。关：每颗音符都立刻结算，和原版一致（最准也最费）。';
			case 'opt_sort_spawn':       en ? 'Sort unspawn notes' : '生成前排序音符';
			case 'opt_sort_spawn_desc':
				en ? 'ON: sort pending notes every frame before spawning (WARNING: extra cost at huge note counts). OFF: trust chart order.'
				   : '开：每帧生成前对未生成的音符排序（物量极大时是额外开销）。关：直接信任谱面原有顺序。';
			case 'opt_nps':              en ? 'Show & compute NPS' : '显示并计算 NPS';
			case 'opt_nps_desc':
				en ? 'OFF: NPS is neither computed nor shown (HUD and score line drop the NPS part). ON: normal.'
				   : '关：完全不统计 NPS 也不显示（HUD 与成绩行都去掉 NPS 段）。开：正常显示并统计。';
			case 'opt_super':            en ? 'SUPER PERFORMANCE MODE' : '超级性能模式';
			case 'opt_super_desc':
				en ? 'No note objects judged: scores settle in bulk from the chart cache, arrows are pure visuals killed on the judgement line and limited by the note cap, spawned with the vanilla time window, characters keep still. Auto-perfect, hand play unusable. Requires a cached (.hcc) chart.'
				   : '不判真实音符：按时间轴批量结算，箭头只作视觉、过判定线即销毁、数量由同屏物量上限截断，生成仍用原版时间窗（不再收紧地平线），角色不播动画。自动全 Perfect，手打不可用。必须走谱面缓存（.hcc）。';
			case 'opt_art_limit':        en ? 'Rating popup speed limit' : '判定艺术字限速';
			case 'opt_art_limit_desc':
				en ? 'ON: judgement/combo popups fire at most 60 times per second (super perf mode). OFF: no limit, fires every frame (costs more).'
				   : '开：判定图与连击字最多每秒弹 60 次（超级性能模式下生效）。关：不限速，每帧都弹（性能开销更大）。';
			case 'opt_strum_fx':         en ? 'Arrow hit FX (super mode)' : '箭头打击特效（超级模式）';
			case 'opt_strum_fx_desc':
				en ? 'ON: both sides arrows light up when notes reach the strum line; at NPS > FPS they stay lit instead (cheap). OFF: no arrow animation at all.'
				   : '开：双方箭头到判定线会亮/弹一下；当 NPS 超过 FPS 时改为常亮（更省）。关：箭头完全不动，最省。';
			case 'opt_char_anim':        en ? 'Character sing anim (super mode)' : '角色唱歌动画（超级模式）';
			case 'opt_char_anim_desc':
				en ? 'ON: characters sing along with hitting lanes, throttled to one switch per 90ms per side. OFF: no singing at all, cheapest.'
				   : '开：角色会跟着命中的轨道播唱歌动作，每侧最快 90ms 切一次（开销极小）。关：完全不播，最省。';
			case 'opt_stage_json':       en ? 'Read stage from chart JSON' : '从谱面读取舞台';
			case 'opt_stage_json_desc':
				en ? 'Only matters when using .hcc cache. ON: load stage/background from the chart JSON as usual. OFF: skip it and use the default stage (faster load, less memory).'
				   : '只在用 .hcc 缓存时生效。开：照常从谱面 JSON 读舞台与背景图。关：不读，直接用默认舞台（加载更快、省内存）。';
			case 'opt_combo_opp':        en ? 'Combo counts opponent notes' : '连击含对手物量';
			case 'opt_combo_opp_desc':
				en ? 'ON (auto-play only): combo counts your notes + opponent notes, and opponent-only moments pop the combo number without a rating icon. OFF: vanilla behaviour (combo = your notes only). Hand play is never affected.'
				   : '开（仅自动播放生效）：连击数 = 自己物量 + 对方物量，对手侧只弹连击数字、不弹评级图标。关：原版口径（连击只算自己的音符）。手打永远不受影响。';
			case 'gs_title':             en ? 'Gameplay Settings' : '游戏设置';
			case 'gs_perfect_window':    en ? 'Perfect Hit Window' : 'Perfect 判定窗口';
			case 'gs_perfect_window_desc':
				en ? 'Changes the amount of time you have for hitting a "Perfect" in milliseconds. Keep it below Sick or Sick becomes unreachable.'
				   : '以毫秒为单位调整 Perfect 判定的时间窗口。必须小于 Sick 窗口，否则 Sick 打不出来。';
			case 'gs_rating_popup':      en ? 'Rating Popup' : '判定弹图';
			case 'gs_rating_popup_desc': en ? 'Toggle the rating popup ("PERFECT" etc). On = show, Off = hide.' : '判定评级弹图开关。开 = 显示，关 = 隐藏。';
			case 'gs_combo_text':        en ? 'Combo Text' : '连击文字';
			case 'gs_combo_text_desc':   en ? 'Toggle the combo art and the combo number. On = show, Off = hide.' : '连击美术字与连击数字开关。开 = 显示，关 = 隐藏。';
			case 'gs_all_notes':         en ? 'All Notes' : '全部音符';
			case 'gs_all_notes_desc':    en ? 'Toggle drawing all notes (arrows). On = show, Off = hide everything.' : '所有音符（箭头）的绘制开关。开 = 显示，关 = 全部隐藏。';
			case 'cn_hint':              en ? 'Enter = confirm    Esc / Back = cancel' : 'Enter 确认   Esc / 返回 取消';
			case 'cn_save_title':        en ? 'Save as new profile (current: ' : '保存为新档案（当前 ';
			case 'cn_rename_title':      en ? 'Rename profile ' : '重命名档案 ';
			case 'opt_gc_collect':       en ? 'Force GC now' : '立即回收一次';
			case 'opt_gc_collect_desc':  en ? 'Run a full collection immediately (debug).' : '立刻做一次完整回收（调试用）。';
			default: key;
		}
	}
}
