# v247 — 普通模式 botplay + 连击含对手物量：我方物量弹出数字也改为「总和」

## 问题
- 普通模式（未开超级性能）+ Bot Play + 「连击含对手物量（Combo counts opponent notes）」下：
  - 对手物量经 v244 的 `opponentNoteHit` 弹出 `combo + oppHits`（总和）；
  - 我方物量走 `botLiteHit` 的 `popUpScore(n)` 没有传 `dispCombo`，弹的还是纯 `combo`（自己连击）。
- 结果双方交替命中时，弹出的数字在「自己连击」和「总和物量」之间来回跳。

## 修复（只出源码，不出编译包）
- `patches/PlayState.hx.patch` → `source/states/PlayState.hx`：
  - `botLiteHit()`：`popUpScore(n, false, false, (cpuControlled && ClientPrefs.data.comboWithOpponent) ? (combo + oppHits) : null);`
  - `goodNoteHit()`：同理传 `dispCombo`（bot 兜底路径也统一）。
- `popUpScore` 里 `dispCombo` 只改弹出的数字，不改真实 `combo`；评级/计分逻辑不变。
- 这样我方与对手的弹出一律是「我方连击 + 对方物量」，和超级性能模式口径一致。
