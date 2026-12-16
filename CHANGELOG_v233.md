# v233 — 长条按钮特效改用「算帧号」驱动（移植 Threadripper Engine）

v232 把长条按钮特效整段删了。这一版重新加回来，但**不再靠每帧 force 重播动画**，
改成 Threadripper Engine 那套：帧号是算出来的。

## 做法

```
since = songPos - 这条轨最近一次命中时刻
age   = holding && since > step ? since % step : since    ← 每走一步重新循环
f     = age / 1000 * 24
a.curFrame = clamp(f, 0, numFrames-1)
```

`playAnim('confirm')` 只在第一次进入时调一次，之后把动画 `paused = true`，每帧只写 `curFrame`。

好处：
- 不会卡在 confirm 第 0 帧（原来每帧 force 重播，看起来像没按）；
- 按钮跟着拍子一步步闪，长条按住期间视觉是连续的；
- 每帧每条轨就是几次整数运算，比 force 重播轻得多。

## 两种模式一致

- **普通模式**：`update` 里每帧调 `spConfirmTick()`，只驱动「还在按住期内」的轨；
- **超级性能模式**：走 `spStrumSide`，`holding` 分支用同一套驱动，普通箭头照旧一次性播一次。

两边共用 `spConfirmDrive()`，`spHoldP/spHoldO` 就是「还按着」的判据。

## 命中时刻的记账

- 超性：`swallowTick` 里只在该音符刚过判定线（`songPos - strumTime < step`）时记一笔，
  **不能每帧都写**，否则 `since` 永远是 0、帧号卡死在第 0 帧；
- 普通模式：`goodNoteHit` / `opponentNoteHit` 的长条段记 `strumTime` 并续 `spHold`。

## 收尾

按住期一结束（`spHold` 过期）就回 `static`，不依赖 `resetAnim` 倒计时。

只出源码，不出编译包。
