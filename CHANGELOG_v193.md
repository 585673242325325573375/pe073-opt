# v193 — 游玩对手谱面手感修复

## 1. 对手侧箭头按完不回落
现象：开「Play Opponent Chart」后手打对手侧箭头，那个箭头的 `confirm` 动画会一直停在最后一帧亮着。

原因：玩家侧的箭头是靠 `keyReleased` 手动 `playAnim('static')` 复位的；对手侧箭头没有这段逻辑，
`goodNoteHit` 里给对手侧播 `confirm` 后 `resetAnim` 还是 0，动画播完就冻在那儿。

修法：`goodNoteHit` 里对手侧命中时给 `spr.resetAnim = Conductor.stepCrochet * 1.25 / 1000 / playbackRate`，
和 `strumPlayAnim` 的时长一致，到点自动回 `static`。

## 2. 物量统计翻倍
现象：开了「Play Opponent Chart」后，HUD 的 `Hits: x/y` 里 y 变成双方之和的两倍。

原因：`generateSong` 按谱面统计了一次 `notesPlayerTotal / notesOppTotal`，缓存路径下 `createNativeHUD`
又扫 packs 累加一次，没有清零，两个口径叠在一起。

修法：`createNativeHUD` 走缓存统计分支时先把 `notesPlayerTotal / notesOppTotal` 清零，再让 packs 扫描重新统计
（开启对手接管时依旧全部计入我方）。

## 说明
- 两侧共用同一组 4 个方向键（同一副键位），按一次会同时尝试命中该方向上的两侧音符，这是设计如此。
- 想让左右各有独立键位，需要另加一套键位绑定，这次没做。

## 改动文件
- `patches/PlayState.hx.patch`