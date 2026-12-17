# v249 — 普通模式手打：我方 NPS 按实际命中，对手 NPS 仍用 TE 谱面时间轴

- `updateNativeHUD()` 拆分两侧 NPS 来源（`spUseChartP / spUseChartO`）：
  - 普通模式手打（非 botplay、非超级性能缓存）：`spUseChartP = false`，我方 NPS 用命中桶统计（不按键为 0）；
    `spUseChartO = true`（有表/检查点/分块时），对手 NPS 继续用 TE `passed(t) − passed(t−1000)`。
  - 普通 botplay、超级性能模式（缓存谱面）：两侧都照旧用 TE。
  - 没有整表/检查点/分块时两侧都退回命中桶。
  - 命中桶每帧始终维护（songHits / oppHits），`chartNotesPassed / oppChartNotesPassed`
    在 `spChartOk` 时照常暴露给脚本。
- 只出源码，不出编译包。
