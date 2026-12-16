# v230 — 长条按钮特效改回 NoHitNote Lite V1.5 的写法

## 问题
上一版为了「不要每帧从头播」，长条 lane 用了「confirm 播完再重播」。
confirm 播完到下一次重播之间会空出一小段，表现就是**长条按住时按钮偶尔不听指令**：
该亮的时候没亮、或者断一拍。这和 lua 版的手感不一样。

## lua 是怎么做的
`Nohitnote_Lite_V1.5.lua` 的 `onUpdatePost`：
- 每帧扫一遍 notes，长条段用 `sustainWindow` 判断到点，命中后 `removeFromGroup` 直接删；
- 帧末对「这一帧有命中的轨」调一次 `strumPlayAnim(lane, 'confirm', true, 0.15, 'bf')`，
  也就是 **force 重播 confirm + resetAnim = 0.15 秒**；
- 没有「播完再重播」这一层，全靠每帧续期。

## 现在
完全照搬：
- `spHoldStrum()` = `playAnim('confirm', true)` + `resetAnim = resetT`，不再判断 `curAnim`；
- 续期固定 **0.15 秒**（lua 的原始值）；
- 长条 lane 和普通箭头 lane 走同一套，三档（全部 / 仅长条 / 关闭）一致；
- 回 static 交给 StrumNote 自己的 `resetAnim` 到期处理。

只出源码 + 编译包。
