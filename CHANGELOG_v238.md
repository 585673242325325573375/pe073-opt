# v238 — 更好的箭头吞食：长条改成缓慢吞噬，不再一节一节

## 问题
超级性能模式下，被判定线「吞掉」的长条是逐段收回的：
每段 Sustain Note 一到自己的 strumTime 就 `active = visible = false` 整段消失，
长条看起来就是一节一节往下掉，而不是被判定线一点点吃掉。

根根上还有一层：`Note.clipToStrumNote()` 的放行条件把它排除在外 ——
`(!mustPress || (wasGoodHit || (prevNote.wasGoodHit && !canBeHit)))`
超性模式下没人真正 hit，`wasGoodHit` 永远是 false，我方长条（mustPress = true）
就走不进裁剪分支，只能等整段被收掉。

## 修法
1. **延后整段收回**（`PlayState`）：开了「更好的箭头吞食」时，
   长条段的收回时间从「到 strumTime 就收」改成「过完自己这一格再收」（`strumTime + 这一格的时长`）。
   这一格的时间里它一直可见，于是下面的裁剪有机会生效。
2. **给长条记自己那一格的时长**（`Note.spStepMs`）：两条建谱路径（普通 / ChartCache）都写入，
   变 BPM 的谱面也能按段各自算，不用当前 BPM 硬套。
3. **放行裁剪**（`Note.clipToStrumNote`）：新增 `spCare` —— 超性 + 更好的箭头吞食 + ignoreNote 的长条，
   两个条件都放行，走原版的 `clipRect` 按判定线裁。

## 效果
- 开「更好的箭头吞食」（默认开）：长条被判定线缓慢吃掉，跟普通模式一个观感；
- 关掉它：仍然是原来那种一节一节收回（那是为了最省，故意保留的）。

只出源码，不出编译包。
