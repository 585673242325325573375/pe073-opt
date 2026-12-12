# v179 — 「连击含对手物量」换页改名

## 变化
`Optimization Settings` → `Visuals and UI`，并改名：

- 英文：`Combo counts opponent notes` → **`Combo Shows Total Notes`**
- 中文：`连击含对手物量` → **`连击改为总和物量`**
- 字段名照旧 `comboWithOpponent`（反射存档，改名会丢旧状态）
- 位置：紧跟在 `Combo Popup` 后面，`All Notes` 前面

`Optimization Settings` 里该项原位置只留一行注释，不占空位。

## 行为不变
开：连击数 = 自己物量 + 对方物量，对手侧只弹连击数字、不弹评级图标（仅自动播放生效）。
关：原版口径，连击只算自己的音符。手打永远不受影响。

## 改动位置
- `add/options/OptimizationSettingsSubState.hx`：删一行 Option
- `patches/VisualsUISubState.hx.patch`：加一块 Option
- `add/backend/Lang.hx`：加英文原文 → 中文的 MAP 词条
