# v191 — 评级名换回原版 0.7.3 那套词

之前底部 HUD 的评级是自定义字母等级（S++ / S+ / S / A / B / C / D / F），这次把**显示名**换回原版 Psych Engine 0.7.3 的 `ratingStuff` 那套词，精准度区间划分完全照 upstream 抄。

## 改动
- `PlayState.hx` 新增 `public static function ratingNameByPercent(p:Float):String`，直接复用文件里原有的 `ratingStuff` 静态表（Lua 改表这里会跟着变）。
- `updateNativeHUD()` 里评级文本由 `letter + ' (xx%) - FC'` 改为 `ratingName + ' (xx%) - FC'`。
- 精准度计算公式、FC 标签（PP / SFC / GFC / FC / SDCB / Clear）保持不变。

## 阈值（与原版一致，严格小于判定）
| 精准度 | 显示名 |
|---|---|
| 0% ~ 19.9% | You Suck! |
| 20% ~ 39.9% | Shit |
| 40% ~ 49.9% | Bad |
| 50% ~ 59.9% | Bruh |
| 60% ~ 68.9% | Meh |
| 69% ~ 69.9% | Nice |
| 70% ~ 79.9% | Good |
| 80% ~ 89.9% | Great |
| 90% ~ 99.9% | Sick! |
| 100% | Perfect!! |

- `Nice` 只占 69%~69.9% 一个百分点，是原版阈值 0.69 / 0.7 夹出来的窄区间，照搬未改。
- `Perfect!!` 是表的最后一项，不参与循环，只有精准度正好 100% 才出现。
- BOTPLAY 下底部仍走「得分 / 连击 / NPS / Note 总合」那一行，不显示评级。

## 改动文件
- `patches/PlayState.hx.patch`