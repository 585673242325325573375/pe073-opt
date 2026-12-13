# v206 — 长条按住 / 对手侧计数 / 缓存重读

## 一、超级性能模式：长条被当成单个箭头

**现象**：开超性后按住长条，箭头只闪一下 confirm 就回 static，人物也只唱一下 —— 跟点一个短箭头没区别。

**原因**：超性模式下长条被拆成一颗颗 sustain 段（每颗都是独立 Note、都被 `ignoreNote` 于判定线当场收掉），特效只按「这一帧有没有音符过线」闪 confirm，没有「这条轨正被按住」的概念。

**修法**：新增 `spHoldEnd[8]`（0~3 我方 / 4~7 对手），建音符时用「头的时间 + sustainLength」登记这条轨的长条唱到什么时候：

- 箭头：`songPosition < spHoldEnd[idx]` 期间保持 `pressed`，不闪 confirm，也不回 static；
- 人物：同一期间钉在这条轨的 sing 上（不重播、不回落 idle），`holdTimer` 每帧清零；
- 登记点覆盖两条生成路径（整表 `buildCacheNote` 与普通 `addNote`）；
- `generateSong` 与「游玩对手谱面」切换时清零，避免串侧。

## 二、游玩对手谱面时，非游玩方不计数

**现象**：开「游玩对手谱面」后，对手侧的 Note 计数恒 0/0、对手 NPS 恒 0。

**原因**：三处都写死了「开对手谱面就把对手侧清零」——`oppHits` 不累加、`notesOppTotal = 0`、`spChartNps` 对手侧 `return 0`。

**修法**：两侧各有各的口径。

- 玩家侧 = 对手谱面（原 mustPress=0）的量，对手侧 = 自己谱面（原 mustPress=1，dad 自动打）的量；
- 结算：`k/ko` 由「ko 丢弃」改成**交换**，两边都进账；
- `opponentNoteHit` 恢复逐颗累加 `oppHits`（不再判断 oppChartPlay）；
- 物量统计两条路径（整表扫 packs / v7 分块）都改成两侧分别计；
- `spChartNps`：`oppChartPlay ? (玩家 ? b-a-must : must)`。

## 三、编辑器来回后谱面加载不出来

**现象**：进过谱面编辑器再退出，之后进歌 / 暂停里进设置 / 重启谱面，谱面都不出来。

**修法**：`Song.loadFromDynamic` 里，`ChartCache.boot` 第一次返回 null 时先 `ChartCache.clear()` 再重试一次 —— 编辑器进出会留下半截内存态（`openEditor()` 自己也会 `clear()`），清干净重读即可，不用重开游戏。文件本身不受影响。

> 这条如果在某些路径下还复现，请告诉我「从编辑器出来时按的是哪个键」（BACKSPACE 回编辑器菜单 / 直接回主菜单 / 还是暂停菜单里进的编辑器），我再按那条路径补。

## 兼容

- 只动 `states/PlayState.hx`、`backend/Song.hx`。
- 出源码，不编译。
