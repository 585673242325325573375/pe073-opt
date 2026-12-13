# v190 — 渲染模式一开就进不去谱面（卡未响应）修复

现象：打开「渲染模式（Render mode）」后进任何谱面都会卡死，窗口被 Windows 标成未响应。

## 根因
1. `RenderRecorder.begin()` 是在 `PlayState.create()` 的**最后一行**调用的，一进来就把
   `FlxG.updateFramerate / drawFramerate` 拉满（v184 硬编码 1200），同时关掉固定步长。
   进谱面后的建谱、资源预热全顶着这个帧率跑，主线程一直被占，界面看起来就是死了。
2. 每帧抓到的画面（720p 约 3.7MB）原来在**主线程**直接 `writeBytes` 写进 ffmpeg 的 stdin。
   1200fps 的目标帧率意味着每秒往管道灌几个 GB，ffmpeg 根本吃不下，管道一满
   `writeBytes` 就把主线程阻塞住 —— 这是「未响应」最直接的原因。

## 修法（v190）
- **延迟开录**：`begin()` 只登记参数、算好输出路径、挂信号，不改任何引擎参数；
  新增 `arm()`，由 `PlayState.startSong()` 在歌曲正式开始（倒计时结束）时才真正开录。
  这样「进谱面 → 加载 → 倒计时」全程按平时的帧率跑，不会再卡在门口。
- **帧率上限 1200 → 240**：渲染速度依旧不受视频帧率限制，但不再无脑灌管道。
- **写入移到后台线程**：新增帧队列（最多 3 帧）+ 写线程，主线程只负责拷贝入队，
  ffmpeg 编码慢时用背压等待（最多 5 秒，极端情况才丢帧并计数），不再阻塞主渲染循环。
- **收尾更稳**：`end()` 先停写线程、把队列冲干净再关管道，最后 `exitCode(true)` 等 ffmpeg 写完 moov；
  帧率、`fixedTimestep`、`timeScale`、`maxElapsed`、`autoPause` 全部还原到渲染前的值。

## 副作用说明
- 录制的视频从**歌曲正式开始**起录，倒计时画面不再进视频（换取「进谱面无卡死」）。
- 队列满时才会丢帧，`trace` 里会打印 `dropped=N`。

## 改动文件
- `add/backend/RenderRecorder.hx`（构建时复制到 `source/backend/`）
- `source/states/PlayState.hx`：`startSong()` 开头 `if (RenderRecorder.pending) RenderRecorder.arm();`
