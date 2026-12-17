# v244 — 普通模式下 botplay + 连击含对手物量：对手物量也会弹连击数字

## 问题
- 未开启超级性能模式（普通模式）时，开着 Bot Play 并启用「连击含对手物量（Combo counts opponent notes）」，
  只有我方（mustPress）音符会弹连击/评级；对手侧音符走 `opponentNoteHit`，只记 `oppHits`，不弹任何数字。
- 超级性能模式下（`superPerfTick` 的 `wantOppOnly` 分支）本来就有：对手侧有物量时只弹连击数字、
  不弹评级图标，数字 = `combo + oppHits`。普通模式缺这块，所以表现不一致。

## 修复（只出源码，不出编译包）
- `patches/PlayState.hx.patch` → `source/states/PlayState.hx` 的 `opponentNoteHit(note)`：
  在 `invalidateNote(note)` 之前新增（仅非长条段、`cpuControlled`、`comboWithOpponent`、`showComboText` 时）：
  ```haxe
  popUpScore(note, true, true, combo + oppHits);
  ```
  - `artOnly=true`：只负责弹图，不重复记账/不重复加判定/不重复喷溅（`oppHits` 已在函数开头加过）。
  - `comboOnly=true`：只弹连击艺术字和数字，不弹评级图标。
  - `dispCombo = combo + oppHits`：弹出来的数字是「我方连击 + 对方物量」，真实 combo 不变，与超级性能模式一致。
- 超级性能模式（`superPerf && ChartCache.active`）下对手音符是 `ignoreNote`，不会进 `opponentNoteHit`，
  不会和 `superPerfTick` 的 `wantOppOnly` 重复弹；两套路径互斥且口径相同。
