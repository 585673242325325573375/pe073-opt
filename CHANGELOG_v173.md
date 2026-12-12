# v173 — 帧率上下限放开到 20–1200

## 改动

- **图像设置 → 帧率**：范围由 `60–240` 改为 **`20–1200` FPS**，按住左右移动速度提到 150（也可以直接回车输入数字）。
- **渲染模式 → 渲染的帧率**：范围同步改为 **`20–1200` FPS**（原 1–1000）。
- **首次启动的默认帧率**：`ClientPrefs.loadPrefs()` 里对刷新率的约束由 `bound(refreshRate, 60, 240)` 改为 `bound(refreshRate, 20, 1200)`，无存档时也不会被 240 卡住。

## 影响

- 20 帧下限用于低配或调试；1200 上限只在解掉垂直同步/高刷屏且机器真的跟得上时才有意义，实际到不了不会影响判定。
- 判定与谱面时间仍然走 `Conductor`，与帧率无关；帧率只影响画面刷新与 `FlxG.elapsed` 的粒度。

## 改动文件

- `patches/GraphicsSettingsSubState.hx.patch`（新增）
- `patches/ClientPrefs.hx.patch`
- `add/options/RenderSettingsSubState.hx`
- `.github/workflows/build-windows.yml`：新增应用 `GraphicsSettingsSubState.hx.patch`

## 状态

仅源码，未编译（按批次约定攒到下次一起编译）。
