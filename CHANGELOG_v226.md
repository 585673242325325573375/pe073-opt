# v226 — 按钮特效三档统一、特效开关真正生效、无着色器覆盖按钮与喷溅

## 1. 「仅长条」/「关闭」档的按钮特效和「全部」档不一样（修）
「全部」档的按钮由吞食逻辑驱动（`playAnim('confirm', true)` + 每帧续 0.15s），
另外两档走的是 `spStrumFx`，用的是 `playAnim('confirm', false)` —— 帧率低/连续命中时不重播，
看起来就是「只有全部档按得响，别的档软趴趴」。现在 `spStrumFx` 统一成同一套参数。

## 2. 关了喷溅/箭头特效，切到「全部」档又自己冒出来（修）
两个来源没看开关：
- `swallowTick` 帧末无条件播 confirm、无条件播角色 sing → 现在分别听
  「箭头打击特效」（`strumFx`）和「角色动作」（`charAnim`）；
- 超性批量喷溅 `spSplashEmit` 只看性能设置里的「超性喷溅」，不看视觉设置里的喷溅总开关 →
  现在两个都要开才喷。

## 3. 「无着色器的箭头」开着，按钮和喷溅还带着色器（修）
- `StrumNote.playAnim`：以前每次播 confirm 都会把 RGB 染色 shader 挂回去，
  现在 `noteNoShader` 开着时一律关掉，按钮也进合批；
- `NoteSplash`：构造时 `shader = null`，喷溅不再走 `PixelSplashShader`。

只出源码 + 编译包。
