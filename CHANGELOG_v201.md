# v201 — 游玩对手谱面的四处统计/特效错位

## 1. 开启后喷溅落在我方

玩家打对手谱面时，音符显示在左边那组（opponentStrums），但喷溅函数默认用了 `playerStrums`，所以喷在右边。改成按 `isOppLane(note)` 选组，音符在哪边就喷哪边。

## 2. 开启后对手物量在涨、我方 hits 不涨

`opponentNoteHit()` 里 `oppHits++` 没有判断开关。开启对手谱面后，自己那侧谱面变成自动播放、走的是 opponentNoteHit，于是这些自动音符全被记成「对手物量」，hits 列表就跑到对手那边去了。

改成 `if (!note.isSustainNote && !oppChartPlay) oppHits++;`——对手谱面归玩家时，自己谱面的自动播放不算对手在打。这和超性能模式里 `if (oppChartPlay) { k = ko; ko = 0; }` 的口径一致。

## 3. 关闭开关后我方 Note 全被算进对手（普通模式）

`generateSong()` 里物量统计原本是 `if (oppTake) notesPlayerTotal++; else notesOppTotal++;`。`oppTake` 只在开启时成立，所以**关闭时所有音符都进了 notesOppTotal，notesPlayerTotal 恒为 0**，左侧显示就成了 `0/0`。

现在按开关分两种口径：

- 开启：只统计对手谱面（`oppTake`），自己谱面的自动音符不计。
- 关闭：按谱面侧正常分（`gottaHitNote` 我方 / 否则对手）。

HUD 分帧统计（扫 packs 那段）同步改成一样的口径，避免开/关两套数字对不上。

顺手修了 v7 分块无表时的估值：以前把 `ChartCache.total`（两侧总和）整个塞给一侧，现在按两侧各半。

## 4. 游戏中途切换开关不生效

`oppChartPlay` 只在 `create()` 读一次，暂停菜单里改完要重开歌曲才见效。

新增 `PlayState.resyncOppChartPlay()`：`mustPress` 的映射是纯取反，所以把已生成音符和 `unspawnNotes` 的 `mustPress` 整体翻一遍，再按新口径重建 `oppLaneNotes` / `selfLaneNotes`。`GameplayChangersSubstate` 里「Play Opponent Chart」挂上 `onChange` 调用它，切换即时生效。

## 改动文件
- `patches/PlayState.hx.patch`
- `patches/GameplayChangersSubstate.hx.patch`