# v219 — 长条两档行为对调：关闭=一直按下，开启=像普通模式那样慢慢吞

## 需求
1. 「一直按下不松开」的常亮效果，从**开启**档挪到**关闭**档；
2. 开启档（超性 + 更好的箭头吞食）的长条不再一节一节消失，要像普通模式那样被判定线慢慢啃掉。

## 改动一：关闭档 —— 长条整段常亮
关闭「更好的箭头吞食」时 `swallowTick()` 不再直接返回，而是只做一件事：

- 扫正在经过的长条段（`strumTime` 落在 [songPos-400ms, songPos+4ms]），把该轨的保持到期时间更新到 `段尾 + 一步`；
- 帧末照常点亮 confirm、保持角色 sing；
- **不删对象、不做判定**，所以超性最省档的性能特征不变（箭头仍然不物化、不逐颗处理）。

## 改动二：开启档 —— 长条平滑吞
- `swallowTick()` 吞到长条段时不再 `invalidateNote()`，对象留在场上；
- 超性里「碰到判定线立刻收掉」的分支对长条放行（`slowSustain`），交给 `clipToStrumNote` 逐格裁剪；
- `Note.clipToStrumNote` 的裁剪条件加一条放行：`(mustPress || !ignoreNote || (superPerf && spBetterSwallow))` ——
  超性的长条是 `ignoreNote`，不加这条的话对手侧长条根本不会被裁（会一直画到屏幕外）；
- 兜底由 `noteKillOffset` 的清理负责（`ignoreNote` 不会触发 miss）。

## 副作用说明
`Note.hx` 这次走 `add/objects/` 整包覆盖（不是新 patch），所以构建脚本不用改。

只出源码，不出编译包。
