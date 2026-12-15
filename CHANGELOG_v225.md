# v225 — 长条按下统一成 Botplay 式；修对手谱模式下 BF 长条动画跑到对方侧

## 1. 「仅长条」档的长条按下表现和「全部」档不一致（修）
两档的长条吞食逻辑本来是同一段代码，差别在**谁在管动画**：
- 「全部」档：箭头也归吞食逻辑管，`spStrumFx` / `spCharSing` 被整体禁掉，动画只有一个来源；
- 「仅长条」档：箭头仍归 `spStrumFx` 管，这两个函数照旧每帧在跑，于是和长条那边的保持动画抢同一个
  StrumNote —— confirm 被反复重启、角色 sing 被打断，表现就是「按一下就没了」。

修法：调用 `spStrumFx()` / `spCharSing()` 之前，把**当前处于按住状态的长条 lane**（`spHoldP` /
`spHoldO`）从掩码里剔掉，调用完再还原。这样长条 lane 只由吞食逻辑驱动，箭头 lane 照旧。

## 2. 超级性能模式下所有档的长条按下统一成 Botplay 式
超性下三档（全部 / 仅长条 / 关闭）按住长条时，都由同一套保持机制驱动：
- 按钮：`playAnim('confirm', true)` + 每帧续 `resetAnim` —— 一直按着不松开，不是闪一下；
- 角色：保持 sing，动作播完才重播。
这就是普通模式 Botplay 按住时的观感，只是驱动来源换成了吞食逻辑而不是真实按键。

## 3. 序曲：游玩对手谱面时 BF 的长条动画跑到对方侧（修）
`swallowTick()` 里判断「这是哪一侧」用的是 `!n.mustPress`，但对手谱模式下
`mustPress` 是整体取反的（`mustPress = oppChart ? !gottaHitNote : gottaHitNote`），
于是 BF 的长条被点亮到对手那组箭头上，角色也换成 dad。

改用和 `spFx`（v194）同一套口径：`isOppLane(n) || (!n.mustPress && !isSelfLane(n))`。
普通模式下两张表都是空的，退化成 `!mustPress`，行为和以前完全一致。

只出源码，不出编译包。
