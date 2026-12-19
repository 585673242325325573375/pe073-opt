# v258 — 时间跳转（Skip Time）常驻暂停菜单，hcc 表驱动也能用

## 需求
以前想直接到某个时间段，只能「进谱面编辑器 → 再退出」，靠编辑器退出重载谱面顺带把时间挪过去。
开着 hcc 时这条绕路直接死掉（退出要重新解析亿级 json / 行为不稳定），等于没有时间跳转。

## 改动
### 1. 暂停菜单常驻 Skip Time
- 原版 `Skip Time` 只在 `chartingMode` 里出现（给打谱用），普通游玩看不到。
- 现在非 charting 时暂停菜单第 3 项固定插入 `Skip Time`（倒计时阶段不显示）。
- 交互沿用原版：上下选中，左右 ±1 秒；**按住 0.5 秒后加速从 45×/秒 提到 200×/秒**（10 分钟 ≈ 按 3 秒到位），回车确认。

### 2. hcc 表驱动模式的跳转真正生效
`clearNotesBefore()` 原来只遍历 `unspawnNotes` / `notes` 两个对象列 —— 表驱动模式下音符根本不在里面，
它是靠 `ChartCache.cursor` 现场生成的，所以这个函数等于什么都没做。新增 hcc 分支：
- `ChartCache.cursor = upperBoundTime(time)`：表按时间有序，二分一次就定位到目标时间之后的第一颗；
- `spSettlePtr` 同步推进：超级性能模式的结算游标不推的话，下一帧会把跳过的整段记成 miss；
- 已物化的音符全部 `invalidateNote`（它们的位置/相位属于旧时间轴），`unspawnNotes` 中转队列一并清空；
- 箭头动画回 `static`，长按截止时间 `spHoldEnd` 清零。

### 3. setSongTime() 之后的收尾：syncAfterSeek()
`Conductor.songPosition` 改了，但 `curStep` / `curSection` / `stepsToDo` / `Conductor.bpm` 都是
「一路推进过来」的状态，不重算就会：BPM 还是原曲开头的、镜头停在跳转前的位置、节号错位。
- BPM：`Conductor.getBPMFromSeconds(t)` 定位到 t 所在的 BPM 段；
- step：内联 `MusicBeatState.updateCurStep` 同一套算式（含 `noteOffset`）；
- 节：按每节 `lengthInSteps` 累加反推 `curSection` + `stepsToDo`（不走 `updateSection` 的 while，
  亿级谱面节数上万，一节一节补会卡；表驱动模式的骨架谱读不到 `sectionBeats`，只能按 lengthInSteps 算）；
- 补一次 `sectionHit()`，让镜头/站位对齐；
- 表驱动模式下把 `spSettlePtr` / `ChartCache.cursor` 双双对齐到 t。

## 边界与风险
- 往前跳：清掉目标时间之前的所有音符，直接从目标时间继续打（分数/血条保留）。
- 往后跳（目标时间早于当前）：仍走原版 `startOnTime + restartSong(true)`，重开时在 create 末尾
  `clearNotesBefore` + `setSongTime` 快进 —— 这两个函数现在都修好了，hcc 下也正确。
- 事件：`eventNotes` 里 t 之前的事件会在跳转后那一帧被 `checkEventNote` 连续补触发一遍，
  BPM/镜头这类状态型事件因此能对齐（代价是视觉效果类事件会一次性闪完）。
- 本次只出源码，未编译验证。

## 变更文件
- `patches/PlayState.hx.patch`（clearNotesBefore hcc 分支 / setSongTime 收尾 / syncAfterSeek / resetHoldInputs）
- `add/substates/PauseSubState.hx`（Skip Time 常驻 + 长按加速 200×）
