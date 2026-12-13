# v202 — 开过 hcc 后二次进歌加载不出谱面

## 原因

`ChartCache.clear()` 只清了音符表，没清那些「跟上一首歌绑定」的分块状态：`chunked`、`blockCount`、`blockBase/First/Off/Part`、`multiPart`、`v6Single`、双块窗口（`winBlock` / `winPrev*`）、预读句柄（`preBlock` / `preBytes`）、检查点（`ckReady` / `ckPlayer`）。

于是开过一次 hcc（尤其是 v7 分块缓存）之后：

- 重开歌曲 / 从设置返回 / 编辑器退出 —— 这些路径都会走 `PlayState.destroy()` → `ChartCache.clear()`，然后重新 `create()`。
- 第二次进歌时 `times` / `packs` 已经是 null，但 `chunked` 还是 true。
- `upperBoundTime()` 看到 `times == null && chunked` 就去调 `ubChunked()`，读 `blockBase` 这些已经被清空的分块表 —— 直接抛异常，NPS/HUD 那一帧就崩了，表现就是谱面加载不出来。

`boot()` 自己的失败分支也只设了 `active = false; total = 0`，同样留着 `chunked` 和块表，下次进歌继续中招。

## 修复

1. 新增 `ChartCache.resetBlockState()`：把分块/窗口/预读/检查点共 38 个静态状态一次性归零。
2. `clear()` 里调用它，并补清 `sectionCount`、`events`。
3. `boot()` 的 catch 分支也调用它（读到一半失败时文件头已经把 `chunked` 写进去了）。
4. `upperBoundTime()` 加保险：`chunked && blockCount <= 0` 直接返回 0，不进分块二分。

这样无论重开、切设置、进出编辑器多少次，第二次进歌都按普通/缓存路径重新判断，不会拿着空表当分块缓存用。

## 改动文件
- `add/backend/ChartCache.hx`