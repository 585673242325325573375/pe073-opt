# v224 — 视觉与界面新增「无着色器的箭头」

## 原理
每颗箭头的颜色是靠 `RGBShaderReference`（`shaders/RGBPalette`）在 GPU 上现算的：
图集本身是固定色，shader 用 r/g/b 三个通道参数把灰度通道重新映射成紫/蓝/绿/红。
代价是每颗箭头都挂一个 shader 引用，绘制前要灌一次通道参数 —— 这会打断 OpenFL 的合批，
**等于每颗箭头一次 draw call**。密集段同屏几千颗，CPU 端就被绘制命令占满。

## 开关
视觉与界面 →「无着色器的箭头」（`noteNoShader`，默认关）：
- **开**：箭头不再走 RGB 染色，直接用图集里原本的颜色。全场景箭头共用一张贴图状态，
  可以合批，密集段的 draw call 从几千降到几十；
- **关（默认）**：照常由着色器染色。

## 实现
- `ClientPrefs.noteNoShader = false`；
- `Note.spApplyNoShader()`：把 `rgbShader.enabled` 置 false（内部会把 `owner.shader` 设为 `null`，
  退回默认 bitmap shader）；
- 因为 `set_r/g/b` 里有 `cloneOriginal()` 会把 shader 重新装回去，所以三处都要补一次：
  构造末尾、`defaultRGB()` 末尾、`set_noteType()` 改色之后。

## 注意
判定、长条裁剪、confirm 动画都不受影响，纯粹是渲染路径变了。
靠 shader 给灰度图上色的自定义 note skin 会变淡 —— 这类皮肤建议保持关闭。

只出源码，不出编译包。
