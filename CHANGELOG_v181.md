# v181 — 控制设置页键名下移 50px（对齐中文动作名）

## 症状
`Controls`（控制设置）页里，右列动作名（Left / Down / Up / Right）在中文模式下用 TTF 绘制并下移过，
左列键名（D / F / J / K）还是位图字母的原位置，两列基线错开一截。

## 修复
键名 `Alphabet` 的初始 y 从 248 改成 298，整体下移 50px，与动作名对齐。

改了两处，必须一起改：
1. `addKeyText()`：首次创建键名（`new Alphabet(textX + 210, 298, key, false)`）
2. `updateBind()`：改键之后重建键名（`new Alphabet(350 + (num % 2) * 300, 298, text, false)`）

只改第一处的话，改完键位会看到键名自己滑回原位 —— 因为 `Alphabet.update()` 是按
`targetY * 1.3 * distancePerItem.y + startPosition.y` 插值的，`startPosition` 来自构造时传的 y。
`updateBind()` 虽然紧接着 `attach.y = bind.y` 覆盖了一次，但下一帧插值还是会把它拉回旧的起始高度。

黑条背景（`AttachedSprite`，`sprTracker = text`）跟的是动作名，不受这次下移影响。

## 改动位置
- `patches/Controls.hx.patch`
