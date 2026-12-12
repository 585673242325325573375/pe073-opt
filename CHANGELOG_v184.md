# v184 — 渲染模式：一次 update 一帧图，速度与目标帧率解耦

## 症状

1. 渲染出来的成品跟实际运行速度差不多，甚至帧率会掉。
2. 把视频帧率调到 30 之类的低值，渲染也没明显变快。
3. 高 NPS 段达不到设定的帧率（设 120 只跑到 80 多），但渲染时间并没有相应变长。

## 原因

三个问题叠在一起：

1. `RenderRecorder.begin()` 里开了 `FlxG.fixedTimestep = true`。
   FlxGame 在慢帧时会在 `while (_accumulator >= _stepMS)` 里**一口气补跑好几次 update**，
   每次 update 都把 `Conductor.songPosition` 推进 1/fps，但 `postDraw` 一帧只抓一张图。
   结果就是：机器画不动的时候，歌往前走得比录下来的帧快——**掉帧不减速，等于偷帧**，
   视频也就被钉在"实时"这个速度上。
2. `loopRate` 跟着目标 fps 走（`unlockFPS ? 1200 : max(30, fps)`）。
   选 30 帧时引擎自己被节流到 30Hz，画得再快也没用，所以低帧率完全不会变快。
3. `Conductor.songPosition` 用 `FlxG.elapsed` 累加，而 `FlxG.elapsed` 会被 `FlxG.maxElapsed`（0.1s）截断。
   高物量卡成 0.15s 一帧时，歌只推进 0.1s，跟判定用的 `elapsed` 形参（固定 1/fps）对不上。

## 改动

`add/backend/RenderRecorder.hx`

- `fixedTimestep` 关掉：一帧只有一次 update、一次抓图，掉帧就真的变慢。
- 新增 `lastRealDelta` / `applyTimeScale()`：用上一帧实测的真实耗时反推 `FlxG.timeScale`，
  让 `FlxG.elapsed` 恰好等于 1/fps。补间、计时器、动画一起按同一节奏走，画面不跳。
  timeScale 夹在 0.001~64 之间（低目标帧率 + 快机器时会算出十几倍，别夹死）。
- `FlxG.maxElapsed` 临时抬到 1.0，慢帧不再被截断。
- `updateFramerate` / `drawFramerate` 固定 1200，不再跟目标 fps 绑定——机器能画多快画多快。
- `end()` 恢复 `maxElapsed`、`timeScale`、`fixedTimestep`、帧率上限，并打一行统计：
  `wall=xx s video=xx s avgFPS=xx (目标 xx)`，可以直接对照渲染耗时和成品时长。

`source/states/PlayState.hx`

- 渲染分支改成 `elapsed = step(); RenderRecorder.applyTimeScale(elapsed);`
- 渲染模式下 `Conductor.songPosition += elapsed * 1000 * playbackRate`，
  不再读 `FlxG.elapsed`，也不跟音频时钟。

## 预期行为

- **渲染速度只取决于机器**：60 秒的歌，30fps 目标约 1800 帧，120fps 目标约 7200 帧，帧数差距直接体现在耗时上。
- 高 NPS 段掉到 80fps 也没关系：只要每帧只推进 1/120 秒，成品就是完整的 120fps，
  代价只是渲染时间变长（7200 ÷ 80 ≈ 90 秒），不会出现画面跳跃或"歌跑得比画快"。
- 渲染结束时日志里 `video=xx s` 应该等于歌曲时长 + 约 2 秒尾巴；`avgFPS` 就是这台机器的实际渲染吞吐。

## 未编译

按用户要求只出源码，没有触发 Windows 构建。