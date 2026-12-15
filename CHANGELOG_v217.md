# v217 — 超性下长条按住时 confirm / 角色动作不连续

## 现象
超级性能模式 + 更好的箭头吞食，长条按住期间判定线箭头一闪一闪，角色唱一下就回待机，不像普通模式那样整条保持。

## 根因
`swallowTick()` 原来是「这一帧吞到了音符才点亮」：

```haxe
if (!anyHit) return;
```

长条的段与段之间是有间隔的（BPM 105 时一步 ≈ 143ms ≈ 9 帧），而 confirm 的 `resetAnim` 只有 0.15 秒。
所以除了段到点的那一帧，其余帧都是「没命中 → 直接 return」，confirm 计时走完就回 static，角色 sing 播完就回待机。

## 修法
给每侧每轨记一个「按住保持到期时间」：

```haxe
private var spHoldP:Array<Float> = [-1e9, -1e9, -1e9, -1e9];
private var spHoldO:Array<Float> = [-1e9, -1e9, -1e9, -1e9];
```

- 吞到长条段时：`spHold[lane] = max(spHold[lane], strumTime + stepCrochet)`；
- 每帧末：只要 `songPos < spHold[lane]` 就把该轨道并入掩码，照常点亮 confirm —— 段间空档也一直亮着；
- 角色动作新增 `swallowHoldSing()`：按住期间保持对应轨道的 sing，只在「动作播完」或「被别的动作顶掉」时重播，不每帧重启；
- 去掉 `anyHit` 早退，改成「两侧掩码都为空才返回」。

普通模式对手侧同样受益（对手长条按住也会持续亮）。

只出源码，不出编译包。
