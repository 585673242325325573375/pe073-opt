# v248 — 普通模式（手打）NPS 不再按谱面时间轴计算，改为按实际命中统计

## 问题
- v242 移植 TE 后，`updateNativeHUD()` 里 `spNpsOk` 只看「有没有整表/检查点/分块」，
  不管是否开启超级性能模式、也不管有没有按键。
- 结果普通模式手打时，即使一个键都没按，NPS（每秒按键 / 统计面板）仍按谱面时间轴
  `passed(t) − passed(t−1000)` 一直上涨。

## 修复（只出源码，不出编译包）
- `patches/PlayState.hx.patch` → `source/states/PlayState.hx` 的 `updateNativeHUD()`：
  `spNpsOk` 增加前置条件 `ClientPrefs.data.superPerf && ChartCache.active`。
  - 超级性能模式 + 缓存谱面：保持 TE 的谱面时间轴 NPS（passed 差值）。
  - 普通模式（含手打 / 普通 botplay）：走原来的命中桶统计（songHits / oppHits 每 100ms 一格、合计 10 格），
    没按键就是 0，按多少显示多少；`chartNotesPassed / oppChartNotesPassed` 在普通模式下也回到 0（不再扫表）。
