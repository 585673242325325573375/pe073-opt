# v183 — 内存峰值挪进 FPS 面板第二行

## 问题

v177 加的「Memory:当前/峰值」是单独一条 `FlxText`，挂在 `uiGroup` 上，位置靠 `FlxG.width - memTxt.width - 12` 算。
但这条文本建的时候给了 `FlxG.width` 的整屏宽，`width` 是容器宽不是文字宽，算出来的 x 直接跑到屏幕左边，
于是它和左上角 FPS 计数器的 `FPS: xxx / Memory: xxx` 叠在一起，看着像多出来一行浮在左上角。

## 改动

- `source/debug/FPSCounter.hx`
  - 新增静态字段 `memCur` / `memPeak` / `peakEnabled`
  - `updateText()` 的第二行改成 `Memory: 当前 / 峰值`（开启时），关闭时退回原版单值 `Memory: xxx`
- `source/states/PlayState.hx`
  - 删掉独立的 `memTxt`（字段声明、create 里创建、每帧更新三处全清）
  - 改成每 0.2 秒把当前占用和本首峰值推进 `FPSCounter` 的静态字段
  - `endSong()` 里置 `peakEnabled = false`，回菜单不残留峰值
- `VisualsUISubState` 选项描述改成「FPS 面板第二行」，`Lang.hx` 中文同步

## 行为

- 开 `Show Memory Usage`：左上角 FPS 下面那行变成 `Memory: 540.14MB / 1.14GB`
- 关：和原版完全一致，`Memory: 540.14MB`
- 关 FPS 显示时整块面板都不显示，和以前一样

## 未编译

按用户要求这批只出源码，没有触发 Windows 构建。