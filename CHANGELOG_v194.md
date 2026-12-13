# v194 — 只打对手谱面 + 英文按键界面位置

## 1. 游玩对手谱面：改为「只按对手物量」

v192/v193 的语义是两侧都要打：对手侧音符归玩家，自己侧音符也归玩家，同一组 4 键同时管两边。

v194 换成单侧模式：

- 开启后，**对手侧音符归玩家判定**（位置仍在左半边、由 dad 唱、箭头仍是 opponentStrums）；
- **自己侧音符转成自动播放**（位置仍在右半边、由 boyfriend 唱、箭头仍走 playerStrums），不再要求按键；
- 谱面位置一律由「音符属于谁的谱面」决定，不再由 `mustPress` 决定，所以开关怎么切左右都不会错位；
- 成绩口径跟着换：HUD 的 `Hits` 分母、NPS、超性能批量结算都只算对手物量；
- 长条同理，自动侧的长条不会再进 miss 判定。

实现上新增 `PlayState.selfLaneNotes` 标记表 + `isSelfLane()`，和 v192 的 `oppLaneNotes` 成对：

- `generateSong()` / `buildCacheNote()`：`mustPress = oppChartPlay ? !gottaHitNote : gottaHitNote`；
- `opponentNoteHit()`：自己侧自动音符改由 boyfriend 唱、播 playerStrums 的 confirm；
- 更新循环里的 strum 组、打击特效记账、重叠消隐分桶改成按「谱面侧」判断；
- 倒计时阶段音符透明度也改成按谱面侧判断（否则关掉对手箭头会连带自己侧的自动音符一起隐身）。

## 2. 英文模式下按键设置界面的键名上移 50px

中文模式为了给 TTF 动作名让位，键名整体下移过 50px（248 → 298）。英文模式动作名没有这段偏移，键名就悬在下面了。

改成按语言取值：`keyNameY()` 返回 `ClientPrefs.data.lang == 'English' ? 248 : 298`，`addKeyText()` 和 `updateBind()` 两处都走它。

## 改动文件
- `patches/PlayState.hx.patch`
- `patches/Controls.hx.patch`