# v251 — 普通模式手打 NPS 命中记录兜底（修「记不入 Note」）

## 修复
- v250 的命中记录写在 `goodNoteHit()` 内部；v251 在 `keyPressed()` 里「按键确认命中」之后加一层兜底：
  - 调用 `goodNoteHit(funnyNote)` 前后对比 `v250HitExpire.length`；
  - 条件：`!cpuControlled`、非「超级性能缓存」、非长条、`funnyNote.wasGoodHit` 且非 Hurt Note；
  - 若内部已经记录（长度变了）则不重复；没记上就在这里直接 `push(Conductor.songPosition + 1000.0)`。
- 列表剪枝逻辑（每帧删掉 `< 当前歌曲时间` 的项，列表长度 = 当前我方 NPS）与面板/HUD 口径不变。

## 变更文件
- `patches/PlayState.hx.patch`（对应 `source/states/PlayState.hx` 的 `keyPressed()`）。
