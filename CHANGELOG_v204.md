# v204 — 跳读下按钮特效 / 人物动作缺失修复

## 问题

开启跳读（jumpRead）后，抽样会把一部分 Note 整个省掉（不物化、不进 `notes` 组）。
v199 给喷溅单独做了「按结算区间扫 lane 位」的通道，所以喷溅一直是对的；
但**箭头 confirm 特效**和**角色唱歌动作**还在逐音符记账 —— 音符不存在就没人记，
表现为：谱面听着对、喷溅也有，但按钮不按亮、人物不张嘴，缺拍。

## 改法

把三样视觉统一到同一份「本帧结算区间 lane 掩码」上，只扫一次、三处共用。

1. `spSplashScan(from, to)` 拆成两半：
   - `spScanSettleLanes(from, to)`：扫 `ChartCache.packs[from, to)`，攒我方/对手各 4bit 掩码
     （bit13 = 谱面 mustPress，`p & 3` = lane；两侧四轨都亮齐提前跳出，平均只扫几十颗）；
   - `spSplashEmit()`：消费这份掩码生成喷溅（每侧每轨每帧最多一个 + 160 池回收，逻辑与原 v199 一致）。
2. `superPerfTick` 结算完一次判定：
   - `spSettlePtr > settleFrom` 时调用 `spScanSettleLanes`，把掩码 `|=` 进 `spFxMaskP / spFxMaskO`（`strumFx`/`charAnim` 有任一开启才累），
   - 需要喷溅就接着 `spSplashEmit()`，**同一份掩码，不重复扫表**。
3. `update` 的 `notes.forEachAlive` 里原来的 40ms 窗口逐音符记账改为**只在没有整表缓存时**（普通谱面 / v7 分块，`packs == null`）才走 —— 那种情况本来就少音符，也不会跳读掉。
4. 掩码清零从帧尾挪到帧首（`update` 进入生成/结算段之前），保证「累积 → 消费 → 下一帧归零」的时序不受提前 return 影响。

## 效果

- 跳读抽样再狠，只要这一帧**结算过**这条 lane 的音符，对应箭头就会闪 confirm、Fv/FD 对应方向就会张嘴唱。
- 频率上限不变：仍是每侧每轨每帧最多一次、每侧每帧最多切一次动作（NPS > FPS 时饱和在帧率）。
- 喷溅、箭头、动作三者现在严格同源，不会再出现「喷溅有、动作没有」的错位。
- 不开跳读 / 不开超性能：走原版路径，行为完全不变。

## 兼容

- 只动 `states/PlayState.hx`，无新增文件、无新增开关、无配置项变化，存档与设置项向后兼容。
- 出源码，不编译。
