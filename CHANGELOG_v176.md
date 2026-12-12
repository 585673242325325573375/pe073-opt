# v176 — 渲染模式首次真正可用（第一版）

## 新增
- `add/backend/RenderRecorder.hx`：逐帧抓画面 + 管道喂 ffmpeg 编码 MP4。
  - `begin(song)`：设置 `FlxG.fixedTimestep = true`，按 `unlockFPS` 顶帧率，建输出目录，挂 `postDraw` 抓帧。
  - `step()`：固定步长 `1 / targetFPS`。
  - `onPostDraw`：`window.readPixels()` 抓游戏区域（`scaleMode.gameSize + offset`），首帧惰性启动 ffmpeg，之后 `stdin.writeBytes`。
  - `end()`：关 stdin、等 ffmpeg 落盘、还原 autoPause、摘钩子。
  - 按 `renderGCRate` 每 N 秒 `Gc.run(false)`。

## PlayState 接线（4 处 + 2 处守卫）
1. `create()` 末尾 `RenderRecorder.begin(SONG.song)`。
2. `update()` 开头：渲染中强制 `elapsed = 1/fps` 且写回 `FlxG.elapsed`。
3. `startSong()`：渲染分支——音量 0 播放 inst 后立刻 `pause()`，`onComplete = null`，`songLength` 取音频长度与最后一颗音符时间的较大值，时间轴从 0 走固定步长推进。
4. 时间推进之后：`RenderRecorder.active` 时用 `songPosition > songLength + 2000` 自己收尾 `finishSong(true)`（音频暂停后 `onComplete` 永不触发）。
5. `resyncVocals()` 渲染时直接 return（不能被 `music.time` 拉回）。
6. `endSong()` 渲染时不写最高分。

## 行为说明
- 只在设置页 `Rendering mode → Enable Rendering Mode` 打开后生效，**默认关闭**。
- 渲染帧率取渲染页的 `Target FPS`（20–1200），与游戏最大帧率解耦；勾选 `Unlock Framerate` 才会不限速猛渲（不勾则按目标帧率实时速度渲）。
- 输出：`assets/gameRenders/<歌名>.mp4`（重名自动加 `_1`）。
- 需要 `ffmpeg.exe` 与游戏 exe 同目录或已加入 PATH；缺失时 `RenderRecorder.lastError` 给出提示并自动停止渲染。
- 渲染模式不播音频（视频本身无声），完成后用剪辑软件贴回音频。

## 已知限制（第一版）
- `Render Path` 只显示不可改（目录选择器未做）。
- `Classic Rendering Mode`（逐帧 PNG）未实现，勾了也走 ffmpeg 管道。
- 渲染时不做全量建 Note 的强制开关，跳读抽样照旧生效。
