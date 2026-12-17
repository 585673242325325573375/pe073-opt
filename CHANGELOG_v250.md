# v250 — 普通模式手打我方「精准 NPS」：命中时刻列表法

## 规则（用户给定）
- 维护一个列表，列表的项目数 = 当前 NPS；
- 每次我方命中往列表里记一项：`歌曲时间(ms) + 1000`（过期时刻）；
- 每帧一次遍历列表，把「某一项小于当前歌曲时间」的过期项删掉；
- 仅限普通模式、手打的我方（不影响对手、botplay、超级性能模式）。

## 实现（只出源码，不出编译包）
- `PlayState` 新增字段：
  - `v250HitExpire:Array<Float>`：命中过期时刻列表；
  - `v250LastT:Float`：上一帧歌曲时间（检测时间回拨用）。
- `goodNoteHit()`：我方非长条音符命中（`!note.isSustainNote`、`!cpuControlled`、且非超级性能缓存模式）时
  `v250HitExpire.push(Conductor.songPosition + 1000.0)`。
- `updateNativeHUD()` 每帧一次（`spHandNormal` 为真时）：
  - 时间回拨超过 50ms（重开/练习跳转）先清空列表；
  - 原地压缩遍历，保留 `过期时刻 >= 当前歌曲时间` 的项（即删掉 `< 当前歌曲时间` 的项）；
  - `spNpsCur = v250HitExpire.length`（列表项目数），随后照常更新 `hudNps` / 最大值 / 统计面板 / 脚本变量。
- 普通模式手打：我方 NPS 现在来自此列表；对手 NPS 仍走 TE 谱面时间轴；普通 botplay 与超级性能模式保持 v249 不变。
