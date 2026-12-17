# v242 — 完整移植 Threadripper Engine 的 NPS 计算逻辑与计算方式

## TE 的实现（buatedz/threadripper）
- `Playfield.stats(t)` 每帧无条件计算：
  - `chartNotesPassed    = store.passed(t, PLAYER)`
  - `oppChartNotesPassed = store.passed(t, OPP)`
  - `chartNPS    = chartNotesPassed    − store.passed(t − 1000, PLAYER)`
  - `oppChartNPS = oppChartNotesPassed − store.passed(t − 1000, OPP)`
  - `chartMaxNPS / oppChartMaxNPS = 每帧读数的历史最大值`
- `NoteStore.passed(t, side)`：按谱面时间（strumTime ≤ t）数**音符头**，长条只算 1 颗
  （susLen 不展开），叠放/合并按原颗数；我方/对手分开。
- 结果通过 `setOnScripts` 暴露给脚本：`chartNPS / oppChartNPS / chartMaxNPS / oppChartMaxNPS /
  chartNotesPassed / oppChartNotesPassed / chartNotesLoaded / chartTotalNotes /
  oppChartTotalNotes / chartNoteCount / keyCount`。
- 第 1 秒滑窗、按谱面时间轴，与命中数/抽样/帧内生成量无关。

## 本次移植（v242）
1. `ChartCache.passed(t, player)`（add/backend/ChartCache.hx）：TE `NoteStore.passed` 的等价实现。
   - 有整表 + 检查点：`upperBoundTime(t)` 二分 + 检查点前缀 `countMust(0, b)` 分两侧，
     复杂度 O(log n)+≤CK_STEP 残余。
   - 分块态（v7，无常驻 packs）或检查点未就绪：按总颗数比例插值（对应 TE 未加载块的线性插值）。
2. `PlayState.spChartNps()` 改为 TE 写法：`passed(t) − passed(t − 1000)`，两侧分别调用；
   保留 v212 的对手谱面换边（`oppChartPlay` 时玩家打的是 chart 的对手侧），结果钳到 ≥0。
3. `updateNativeHUD()`：NPS 改为**每帧无条件计算**（TE 也是每帧算，不跟 showNps 开关走），
   `chartMaxNPS/oppChartMaxNPS` 用 Float 字段保存（原 Int 字段保留给 HUD 取整显示）；
   没有整表/检查点也没分块时才退回旧的命中桶统计。
4. `setOnScripts` 暴露与 TE 同名的脚本变量：
   `chartNPS / oppChartNPS / chartMaxNPS / oppChartMaxNPS / chartNotesPassed /
   oppChartNotesPassed / chartNotesLoaded / chartNoteCount / chartTotalNotes /
   oppChartTotalNotes / keyCount`（数值为 Float，HUD 显示仍向下取整）。
5. HUD 文案、显示开关、物量统计（notesPlayerTotal/notesOppTotal）保持原样。

## 未移植
- TE 编辑器的 NPS 曲线（ChartNpsGraph，50ms 槽 + 1 秒窗口柱状图）和选歌界面
  ChartMeta 的 avgNps/peakNps（按 1 秒分桶）——本版只移植运行时的 NPS 计算。

只出源码，不出编译包。