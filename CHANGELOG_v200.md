# v200 — 「游玩对手谱面」中文模式下显示英文

## 原因

Gameplay Changers 里的选项名是英文硬编码（`new GameplayOption('Play Opponent Chart', 'opponentplay', ...)`），显示时经过翻译表 `Lang.MAP` 查中文。这张表里有 `Practice Mode`、`Botplay`，唯独没有 v192 新加的 `Play Opponent Chart`，查不到就原样输出英文。

构建脚本里还有一步会在编译时把 `new Alphabet(200, 360, optionsArray[i].name, true)` 替换成走 `Lang.tr` 的版本，所以这个英文名一路穿到界面上。

## 修复

1. `add/backend/Lang.hx` 的映射表加一行：
   `"Play Opponent Chart" => "游玩对手谱面"`
2. `substates/GameplayChangersSubstate.hx` 里直接改成 `new Alphabet(200, 360, backend.Lang.tr(optionsArray[i].name), true)`，让源码本身就带翻译，不再依赖构建脚本那步替换（脚本再做一次替换是幂等的，不会冲突）。

中文模式显示「游玩对手谱面」，英文模式仍显示 `Play Opponent Chart`（`Lang.tr` 在英文下原样返回）。

## 改动文件
- `add/backend/Lang.hx`
- `patches/GameplayChangersSubstate.hx.patch`