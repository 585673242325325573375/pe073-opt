# v253 — 新增「长条箭头不透明」开关（视觉效果与界面，默认关）

## 需求
- 在「视觉效果与界面」里加一个开关：开启后长条（hold）箭头不再半透明。

## 实现
- `ClientPrefs` 新增 `solidSustain:Bool = false`（默认关，存进 settings 自动持久化）。
- `VisualsUISubState`：在「无着色器渲染」下面加一个 bool 选项「长条箭头不透明」，中英文案走 `Lang.t()`。
- `Note.hx`：长条段初始化原来写死 `alpha = 0.6; multAlpha = 0.6;`，改成按开关取 `1` 或 `0.6`。
  - 长条在 `PlayState` 倒计时阶段会被 `note.alpha = note.multAlpha` 重置，所以改 `multAlpha` 才是生效点；
  - `followStrumNote()` 的 `copyAlpha` 分支本来就乘 `multAlpha`，一并跟着变成 1。
- 只影响长条段的常态透明度：漏接（`tooLate`）压到 0.3 的变暗、中滚对手侧 `×0.35` 的压暗都保持原样，未命中依然看得出来。

## 变更文件
- `add/backend/ClientPrefs.hx`
- `add/backend/Lang.hx`
- `add/objects/Note.hx`
- `patches/VisualsUISubState.hx.patch`
