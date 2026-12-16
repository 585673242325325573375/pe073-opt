# v240 — 超性模式也有了长按按钮特效（照普通模式的表现搬过来）

## 之前为什么不按
超级性能模式里长条是 `ignoreNote = true`，不逐颗走 `goodNoteHit`，
所以没人给按钮播 confirm —— 长条过去时按钮只是闪一下（箭头打击那次），
然后立刻回 static。普通模式里长条是每段命中都 playAnim('confirm')，
首尾相接看起来就是「一直按着」。

## 改法
1. **每帧标记「哪条轨正在被长条按着」**（`spHoldKeep[8]`，0..3 我方、4..7 对手）：
   在 notes 循环里，遇到正在过线的长条段（`superPerf` + `ignoreNote` + `isSustainNote`，
   `songPos` 落在 `[strumTime, strumTime + 这一格)` 之间）就点亮对应轨。
2. **`spStrumSide` 优先处理按住**：这条轨被标记时 `playAnim('confirm', false)`（force=false，
   不重播帧号，不会每帧从第 0 帧抽一下），`resetAnim = 0.06` 让它停在 confirm 不回 static，
   `spLaneAge` 归零。
3. **帧末清零**：`spStrumFx()` 消费完把标记清空，下一帧由 notes 循环重新累积。

段与段首尾相接，所以整条长条期间这条轨一直亮着 = 按住；长条一结束，标记不再点亮，
`spLaneAge` 正常累加，超过 `SP_FX_HOLD` 就回 static。

## 边界
- 只在超级性能模式生效（普通模式本来就是原版行为，没动）；
- 跟着「箭头打击特效」总开关走：那个关掉，长按按钮特效也一起关（本来就是同一套）；
- 和 v238 的缓慢吞噬互不干扰：一个管长条贴图怎么被吃掉，一个管按钮怎么亮。

只出源码 —— 这次按你的要求，源码和编译包一起出。
