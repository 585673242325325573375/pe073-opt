# v214 — 修复「普通模式对手侧吞箭头没生效」

## 现象
v213 编译包里，普通模式下对手侧箭头完全没有走新移植的吞咽逻辑，表现和以前一样（完整 opponentNoteHit 流程）。

## 根因
`swallowTick()` 里用 `isOppLane(n)` 判断对手侧：

```haxe
public static inline function isOppLane(n:Note):Bool return n != null && oppLaneNotes.exists(n);
```

`oppLaneNotes` 只在**「游玩对手谱面」模式**下登记音符。普通模式（即不开对手谱面）里，对手音符根本不在这张表里，
`isOppLane()` 恒为 false → 全被 `if (!superOn && !oppSide) continue;` 跳过，一个都吞不掉。
超性那条路没受影响，是因为超性下不按侧过滤。

## 修法
改用 `mustPress` 判断侧：

```haxe
var oppSide:Bool = !n.mustPress;
```

- 普通模式：对手音符 `mustPress == false` → 正确识别为对手侧，走吞咽；
- 我方音符 `mustPress == true` → 不吞，仍走原生判定；
- 超性：双方都吞，`oppSide` 只用于决定用 dad/opponentStrums 还是 boyfriend/playerStrums，`!mustPress` 的取值同样正确。

其余逻辑（到点容差 12ms、掉帧补吞 220ms、每侧每轨每帧一次 confirm、角色动画节流）保持不变。

只出源码，不出编译包。
