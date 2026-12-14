# v212 — 更好的箭头吞食 + 对手谱面下非游玩方统计修复

## 一、新增：更好的箭头吞食（性能设置，默认开）
- 开关名：`spBetterSwallow`，文案「更好的箭头吞食」。
- 开（默认）：超级性能模式不再对窗口内的音符做抽样丢弃，逐颗建，箭头正常到达判定线再被吞，
  观感与普通模式一致；代价是密集段每帧建得更多。
- 关：回到跳读抽样（`spJumpSpawn` 的和弦组抽样 / 分侧配额抽样），箭头会缺，但性能最省。
- 实现点：`spJumpSpawn` 里新增早退分支，逐颗 `buildCacheNote`；被同屏上限挡住时游标停在原地，
  下一帧继续补，绝不吞颗（不会出现「整段消失」）。

## 二、修复：开「游玩对手谱面」时非游玩方完全不统计
以前这侧被硬编码清零，表现是 HUD 的对手 Note、NPS 一直是 0。

- `spChartNps`：`oppChartPlay` 不再 `return ... : 0`，改成玩家侧给对手物量、另一侧给我方物量，两侧都有数。
- `superPerfTick`：原来的 `k = ko; ko = 0;`（把另一侧清空）改成交换 —— 成绩仍只算对手物量（保持 v194 的设计），
  另一侧计数保留，只进 HUD 显示。
- `opponentNoteHit`：去掉 `&& !oppChartPlay`，非游玩方命中照常累加 `oppHits`。
- HUD 物量分母：分块态不再把 `notesOppTotal` 置 0；整表态改成两侧都计数，只是把「哪一侧算玩家」换边。

## 三、统一：普通模式对手吞箭头改用我方 botplay 的方式
- `opponentNoteHit` 的动画改成每 lane 每帧最多播一次（新增 `animFrameNo/animFrameSeen/animLanesBusy`，
  `update` 开头自增帧号），长条只续 `holdTimer` 不重播 sing。
- 低 NPS 下与原来无差别（一帧只有一颗），高 NPS 下不再每颗都打断一次动作。

只出源码，不出编译包。
