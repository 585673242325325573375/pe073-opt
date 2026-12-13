# v207 — 对手谱面模式下按下动画落错侧

## 现象

开启「游玩对手谱面」后按键，箭头的按下动画（pressed）出现在我方箭头上，但玩家实际按的箭头显示在对手侧位置。

## 原因

v194 把音符的**显示位置**改成了「按谱面侧」——对手谱面的箭头挂在 `opponentStrums` 那一组。
但按键的两处输入动画还写死在我方：`keyPress` 播 `pressed`、`keyReleased` 播 `static` 都取 `playerStrums.members[key]`。
（`goodNoteHit` 里的 confirm 在 v194 就按 `oppLane` 分过组了，所以只有「按下/松开」这两个动作错侧。）

同一类问题在超性特效里也有：v204 的 lane 掩码按 `packs` 的 bit13（谱面原始 mustPress）分侧，而显示侧被 `oppChartPlay` 翻转过，于是特效亮在了错的箭头组上。

## 修法

- `keyPress`：按下时按 `oppChartPlay` 选组（`opponentStrums` / `playerStrums`）；
- `keyReleased`：松开复位同样选组；
- `spScanSettleLanes`：分侧判定加一次翻转（`oppChartPlay` 时 `selfBit = !bit13`），让超性特效、喷溅、长条按住都落在玩家实际按的那一侧。

## 兼容

- 只动 `states/PlayState.hx`。
- 出源码，不编译。
