# v241 — 超性模式长条「按住唱歌」+ 关掉更好的箭头吞食后长按按钮特效失效的修复

## 问题 1：超性模式下长条没有长按唱歌动作（跟按一下普通键一样）
超级性能模式的角色唱歌由 `spCharSing()` 用「本帧结算区间的 lane 掩码」驱动：
ChartCache 的 packs 里长条**只有头这一条**（尾巴是在 buildCacheNote 里按 susLen 现场展开的），
所以长条除了头那一下之外整段都没有掩码 → 角色播完一次 sing、`holdTimer` 到期就回 idle，
观感上就是「按一下就没了」，没有普通模式按住长条时一直唱的状态。

**改法**：新增 `spHoldEnd[8]`（0..3 我方、4..7 对手，存「按到 songPosition 多少毫秒」）。
`spScanSettleLanes()` 扫 packs 时看到 `susLens[i] > 0`（长条头）就记
`times[i] + susLen + stepFor(sec)` 作为该轨的按住截止时间。`spCharSing()` 每帧：
- 若这一帧有新的命中（掩码触发），照常 `spSingOne` 切动画，仅 `holdTimer = 0` 续时；
- 否则只要某轨还在按住区间内，就 `spHoldSing()`：只续 `holdTimer`（对齐普通模式 botplay 长条段
  「只续时、不重播动画」），角色若已被别的动作顶掉才把这条轨的 sing 接回来。
- `holdTimer` 一直归零 → `playerDance()` / `Character.update` 不会把角色切回 idle；
  长条到期后不再续时，按原阈值自然回落。

## 问题 2：关掉「更好的箭头吞食」（`spBetterSwallow=false`）后长按按钮特效不生效
v240 的按住标记是在 notes 循环里看**可见的长条 Note**。关掉更好的箭头吞食后
`spJumpSpawn()` 走抽样分支，把大量音符（包括长条段）整个丢弃不生成 → notes 里看不到长条 →
`spHoldKeep` 点不亮。

**改法**：按钮特效的按住判断不再依赖可见 Note，统一改成 `spHoldEnd[idx] > songPosition`：
- 有 ChartCache 整表时（`fxByTick`）由 `spScanSettleLanes()` 从 packs+susLens 直接算，
  抽样丢音符也照样有效；
- 没有整表（v7 分块 / 普通谱面）时保留 notes 循环里的现场累积，但去掉了 `strumFx`
  和「是否开更好吞食」的限定，条件与有表路径一致。

## 其它
- `spScanSettleLanes()` 去掉了「双方四轨都亮齐就提前 return」的提前退出 ——
  按住截止时间需要扫完整段结算区间才能不漏掉长条头。
- `superPerfTick()` 检测到 `songPosition` 时间回拨（练习跳转/重开）时清空 `spHoldEnd`，
  避免旧时间轴残留按住。
- 只在超级性能模式生效；普通模式未改动。

只出源码，不出编译包。