# v192 — 游玩对手谱面（Play Opponent Chart）

新增一个玩法开关：把对手侧的谱面也交给玩家打。

## 开关在哪
Gameplay Changers（暂停 → Options → 就是 Scroll Speed「流速」那一屏）→ **Botplay 正上方** → `Play Opponent Chart`。

## 开启后的行为
- 对手侧的音符（原来自动播放、不判定）现在也归玩家判定。
- **位置和方向不变**：音符还在左边对手那四列，不镜像、不搬到右边。
- 玩家按对应的方向键就能打到对手侧的箭头，判定图/连击/分数/准确率/血量全部算玩家的。
- 没打中算玩家 miss，掉血、断连击。
- 命中时是对手角色（dad）做唱歌动作、对手侧箭头亮，符合「手打打在对方上」。
- 关闭对手箭头显示（Opponent Notes 关）时，只要开了这个开关，对手箭头仍会显示出来，否则没法打。

## 实现要点
- **没有新增存档字段**：原版 0.7.3 的 `ClientPrefs.gameplaySettings` 里本来就躺着一条一直没用过的 `'opponentplay' => false`，这次直接把它用起来。
- `PlayState.oppLaneNotes`（`haxe.ds.ObjectMap<Note, Bool>`）标记「对手侧但归玩家打」的音符。
  没有给 `Note` 加字段，因为 `Note.hx` 不在构建脚本的补丁列表里 —— 给它加字段就得改 workflow，那会直接触发一轮构建。
- 生成（JSON 路径 `generateSong` + 缓存路径 `buildCacheNote`）：`mustPress = 自己 || 对手接管`，接管时**不做右移半屏**，保持对手侧坐标。
- 判定（`goodNoteHit`）：按侧选择角色（dad / boyfriend）与箭头组（opponentStrums / playerStrums）；`strumPlayAnim` 的 isDad 参数同步。
- BOT（`botLiteHit`）：对手侧命中同样让 dad 唱、对手箭头亮，两套 lane 状态分开记。
- 更新循环：箭头归属组、打击特效掩码、重叠消隐的 lane 键都按侧区分。
- 超级性能模式：对手物量直接并入我方批量结算（`k + ko` 全算玩家）。
- HUD：物量统计与 NPS 按「对手算自己」口径计数。
- 去重修正：`noteMiss` 的同时间重复清理、`keyPress` 的双击去重都加了「同侧」条件，避免左右两侧同轨音符互相误删。

## 限制
- 开关在暂停菜单里改动后，**要重开谱面才生效**（和 Practice Mode 一样是进谱时读取）。
- 超级性能模式下本来就不逐颗判定，这个开关在那里表现为「对手物量计入我方」。

## 改动文件
- `patches/PlayState.hx.patch`
- `patches/GameplayChangersSubstate.hx.patch`