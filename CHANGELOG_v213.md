# v213 — 吞箭头移植（NoHitNote Lite V1.5 思路）+ 超性长条持续按下 + 编辑器后 hcc 失联修复

## 一、吞箭头：移植 NoHitNote Lite V1.5 的「到点即吞」
原 lua 每帧倒序遍历 notes，到点就把 strumTime 对齐 songPos、播角色动作、`removeFromGroup` 删掉，
帧末每轨最多播一次 confirm（resetAnim 0.15s）。因为长条是逐段被吞，按住期间那条轨道会一直亮。

移植进 `PlayState.swallowTick()`，作用范围按你的要求：

- **普通模式**：只吞**对手侧**，取代原来 `opponentNoteHit` 那一整套（播动画 → confirm → 喷溅 → lua → invalidate）。
- **超级性能模式 + 更好的箭头吞食开启**：**双方都吞**。
- **超级性能模式 + 更好的箭头吞食关闭**：完全不碰对象，还是最省的那条路。

与 lua 的有意差异：

- 计数/成绩不在这里做：超性仍由 `superPerfTick` 批量记账，普通模式对手侧不计成绩。
- 角色动画每帧每侧每轨最多一次（lua 是每颗都播，高 NPS 会卡）；长条只续 `holdTimer` 不重播 sing。
- 吞的时候不播 hitsound、不弹评级，只保 visual + 不让它变成 miss。
- 自带 12ms 到点容差 + 220ms 掉帧补吞窗口。

**副作用**：普通模式对手侧不再触发 lua 的 `opponentNoteHit` 回调（这正是「替代」的代价），喷溅由 `spawnNoteSplashOnNote` 补。

## 二、超性长条按住没有持续动画
就是上面那套的副产品：长条每一段到点都会走一次吞 + confirm，`resetAnim` 0.15s 每帧续，所以按住期间
判定线箭头一直处于 confirm、角色一直保持对应 sing（`holdTimer` 每帧归零），不再「按一下就回待机」。

## 三、编辑器 / 重置曲目 / 进设置回来后加载不到谱面（hcc 失联）
根因：`openChartEditor()` 以前把 `ChartCache.stubJson` / `stubFolder` 一并清空。退出编辑器后就再没有
「上次是哪个 json 的缓存」这条线，之后重置曲目、进设置再退出都会掉回完整 json 谱，谱大了直接加载不出来。

修法：
1. 打开编辑器只 `ChartCache.clear()`（表必须清，否则编辑器测试播放读到旧表），**不再清 stub 信息**；
2. 置静态标记 `PlayState.editorStubRestore = true`；
3. `PlayState.create` 的重挂条件加上该标记，重挂一次后立即清零（只补一次，失败也不会卡住）；
4. 空表保护（v211）仍在：缓存是空表就回落 json，绝不出现「只有音乐和倒计时」。

本版出源码 + 编译。
