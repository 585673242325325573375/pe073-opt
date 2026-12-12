# v172 — 渲染模式设置页（只搬 UI，无功能）

## 新增：Options → 渲染模式

从 JSE（JS Engine）的 `Game Renderer` 设置页整页搬过来，字段与范围一一对应。**这一版只有设置项，没有任何实际行为**：打开「渲染模式开关」不会录屏、不会生成视频、不会改变帧率。

| 设置项 | 字段 | 类型 / 范围 | 默认 |
| --- | --- | --- | --- |
| 渲染模式开关 | `ffmpegMode` | 开关 | 关 |
| 渲染的帧率 | `targetFPS` | 1–1000 FPS | 60 |
| 渲染时解除帧率上限 | `unlockFPS` | 开关 | 关 |
| 视频码率 | `renderBitrate` | 1–100 Mbps | 5.00 |
| 视频编码器 | `vidEncoder` | libx264 / libx264rgb / libx265 / libxvid / libsvtav1 / mpeg2video | libx264 |
| 输出路径 | `renderPath` | 字符串（暂不可改） | assets/gameRenders/ |
| 经典渲染模式 | `oldFFmpegMode` | 开关 | 关 |
| 无损截图（PNG） | `lossless` | 开关 | 关 |
| JPEG 质量 | `quality` | 1–100 | 50 |
| 渲染时 GC 间隔 | `renderGCRate` | 0–60 秒 | 5.0 |

「渲染的帧率」说明里写清了它和游戏最大帧率的关系：**渲染的帧率 = 输出视频的帧率；游戏最大帧率只影响渲染快慢，不影响视频帧率。**

所有字段都按现有机制自动存进存档（`ClientPrefs` 是反射式读写，新增字段无需改存档逻辑），等渲染器实现后直接接上即可。

## 调整：结算标签一律英文

`Lang.hud('clear')` 原先中文下返回「通关」，现在固定返回 `Clear`。配合已有的 `PP / SFC / GFC / FC / SDCB`，中文模式下结算标签也全是英文缩写，不再中英混排。

## 改动文件

- `add/options/RenderSettingsSubState.hx`（新增）
- `patches/OptionsState.hx.patch`：主设置菜单加 `Renderer` 项
- `patches/ClientPrefs.hx.patch`：新增 10 个渲染字段
- `add/backend/Lang.hx`：渲染页全部词条 + `clear` 改英文
- `.github/workflows/build-windows.yml`：拷贝新设置页

## 说明

- 打开「渲染模式开关」后进歌，游戏行为与之前完全一致——这是预期行为，功能留到下一版。
- 菜单标题在中文下显示「渲染模式」，英文下为 `Renderer`。