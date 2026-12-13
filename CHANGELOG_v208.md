# v208 — 录制模式（实时录制）

## 新增：设置 → 录制模式
设置主列表在「渲染模式」之后新增第九项「录制模式」（中英文齐平），子页面照搬渲染模式的选项，但去掉两项：

- **输出帧率**：实时录制跟着游戏实际帧率走，没有独立帧率。
- **解除帧率上限**：解除后游戏跑得比实时快，录出来就是快放。

剩余八项：录制模式开关 / 视频码率 / 视频编码器 / 输出路径 / 经典模式（逐帧存图）/ 无损截图 / JPEG 质量 / GC 间隔。

## 行为
1. 开关打开后，进入任意谱面自动开始实时录制；加载、倒计时、暂停界面不进录像。
2. 录制帧率 = 当前实际绘制帧率，不改 timeScale、不改 fixedTimestep、不碰帧率上限，所以画面与声音严格同步。
3. 打完（finishSong）先停音频、收尾编码，然后弹窗询问是否保存：
   - **回车** = 保存：`.tmp` 重命名为正式 MP4，文件名带歌名 + 时间戳。
   - **ESC** = 丢弃：删除临时文件。
4. 中途退出谱面、切歌即丢弃，不弹窗。
5. 渲染模式与录制模式同时打开时，渲染模式优先，录制模式不启动。

## 实现
- 新增 `backend/LiveRecorder.hx`：与离线渲染完全独立的时间轴，不走 `1/fps` 步进，只 hook `postDraw` 抓帧；掉帧时最多补 4 帧；经典模式存图、非经典模式走 ffmpeg 管道 + 后台写线程。
- 新增 `substates/RecordSavePrompt.hx`：半透明提示层，0.35 秒后接受输入，关闭时回调 `PlayState.resumeFinishSong()`。
- 新增 `options/RecordSettingsSubState.hx`：八项设置页。
- `ClientPrefs` 新增 `recordMode`；`OptionsState` 新增入口并把行距收到 58、字号 0.6 以容纳九项；`Lang` 补主菜单与八项文案（双语文案）。
- `PlayState`：create 里 `LiveRecorder.begin()`、startSong 里 `arm()`、finishSong 里 `stopEncoding()` + 询问 + `recPromptDone` 防重入。
