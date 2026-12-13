# v186

## 修复：内存峰值在菜单里不显示，必须先进一次谱面
现象：打开「内存占用显示」后，标题/选歌界面 FPS 面板第二行只有单值，
进一次谱面再退出才会出现 `当前 / 峰值`。

原因：采样代码写在 `PlayState.update()` 里，只有谱面在跑时才推值到 `FPSCounter`；
主菜单没有 PlayState，`peakEnabled` 一直是 false，于是回落到原版单值显示。

改法：
- 采样搬到 `debug.FPSCounter` 内部（`updateMemory()`），由 `__enterFrame` 常驻执行，
  0.2 秒一次；Main 里那个实例一直在场景中，所以标题、选歌、设置页全都有值。
- 峰值清零改成请求式：`FPSCounter.peakResetPending = true`，由 PlayState 创建时置位，
  下一帧采样时清零，保证「每首谱面峰值从 0 开始」。
- `FPSCounter.peakEnabled` 删除，显示条件改为「`showMemoryHud` 打开且已有峰值」。
- `PlayState` 删除 `memPeak` / `memAccum` 字段与 `update()` 里的推值代码，
  `endSong()` 不再把显示退回单值，退出谱面后峰值继续保留并继续累计。
- `hideHud` 不再屏蔽内存行：内存行由「内存占用显示」这一个开关独立控制。

## 打包
- 本次只出源码，不触发构建。
