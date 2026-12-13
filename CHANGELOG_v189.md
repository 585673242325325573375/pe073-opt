# v189 — 内存峰值（Memory 当前/峰值）三处残留修复

沿用 v186 的常驻采样架构（采样留在 `FPSCounter.updateMemory`，不回到 PlayState 推值），
本次只修三处行为：

## 1. 进新谱面峰值不再掉回几百 MB
v186 在 `PlayState.create()` 里置 `FPSCounter.peakResetPending = true`，每首谱面把峰值清零，
于是上一首累计到的 3 点几 G 一进新谱面就变成当前堆的几百 MB。
v189 删除该请求位（`peakResetPending` 字段一并移除），峰值改为**整个进程累计**：
从程序启动（或开关打开）起只增不减，跨进/出谱面、回主菜单都保持。

## 2. 关闭开关后不再残留「当前 / 峰值」
v183 的显示判据是 `peakEnabled && memPeak > 0`，`peakEnabled` 在谱面里被置 true 后不会因关开关而复位，
所以会出现「关了还在显示峰值、必须进一次谱面再关才恢复」。
v189 显示判据只用 `showMemoryHud`；且在开关关闭的那一帧把 `memCur / memPeak` 一并清 0，
重新打开时不会先闪一下很久以前的旧峰值，而是立刻从当前值重新累计。

## 3. 峰值实时性
采样节流从「累加 deltaTime 到 200ms」改成**绝对时间戳** `haxe.Timer.stamp() + 0.2`：
不受 timeScale（渲染模式）和 deltaTime 单位影响，开启开关的下一帧就立刻采一次值，
之后稳定 5Hz 刷新，不会出现「开了半天不动、偶尔才跳一下」。

## 改动文件
- `source/debug/FPSCounter.hx`：删 `peakResetPending` / `memAccum`，加 `nextMemSample`；
  `updateMemory()` 改为绝对时间节流、关闭时清空、峰值不清谱面。
- `source/states/PlayState.hx`：删除 `FPSCounter.peakResetPending = true;`（进谱面不再重置峰值）。
