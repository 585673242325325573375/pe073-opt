# v215 — 修复「超性 + 更好箭头吞食」仍然不吞

## 现象
超级性能模式下打开「更好的箭头吞食」，双方箭头还是老样子，长条按住也没有持续 confirm。

## 根因
`buildCacheNote()` 里有这一行：

```haxe
if (ClientPrefs.data.superPerf) swagNote.ignoreNote = true;
```

超性下**所有**缓存音符都被标成 `ignoreNote`（它们只是视觉，不参与判定）。而 `swallowTick()` 一开始就
`if (n.ignoreNote || ...) continue;` 把它们全跳过了 —— 等于超性永远走不到吞咽逻辑。
普通模式没这个问题，因为那里的音符 `ignoreNote` 是正常的 false。

## 修法
1. 跳过条件拆开：`ignoreNote` 只在**非超性**时作为跳过依据；超性 + 更好的吞箭头时照吞。

```haxe
if (n.hitByOpponent || n.wasGoodHit) continue;
if (n.ignoreNote && !superOn) continue;
```

2. 同一时间只让一套驱动视觉：超性 + 更好的箭头吞食时，`spStrumFx()` / `spCharSing()` 不再按掩码重复播
（否则 confirm 和 sing 每帧被重启两次，看起来更抖），confirm 与角色动画统一由 `swallowTick()` 负责。

只出源码，不出编译包。
