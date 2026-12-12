# v180 — 修「进出设置后标题变黑、下移、整页糊成一坨」

## 症状
第一次进「游戏设置」一切正常（标题紫描边、选项黑字）。
按 ESC 出去，再按回车进来，标题也跟着变成黑粗字并往下掉一截，整页看着像糊了一层厚涂。
更糟的是：设置里开过一次之后，**暂停菜单、歌曲选择这些界面的中文也一起变黑**。

## 根因
`Alphabet.zhBlackText` 是个静态开关，控制「中文用黑字且下移 50px」。
`BaseOptionsMenu.create()` 里它在**标题创建之后**才被置 true，而且**从来没人复位成 false**：

1. 第一次进入：标题在白字阶段创建 → 正常紫描边；选项黑字。
2. 离开时没人复位 → 静态变量一直是 true。
3. 第二次进入：标题也在 true 状态下创建 → 标题变黑字、下移 50px、丢掉黑描边。
4. 黑字没有描边，压在紫色背景上就是「厚涂」；下移就是「下降」；黑字就是「变黑」。
5. 同一个残留还会污染暂停菜单、歌曲选择等所有用 `Alphabet` 画中文的界面。

## 修复
- `BaseOptionsMenu.create()`：在创建标题**之前**显式 `Alphabet.zhBlackText = false`，标题永远白字描边，不再随进出次数变化。
- 新增 `BaseOptionsMenu.destroy()`：`Alphabet.zhBlackText = false`，把静态开关还回去，其他界面不再被污染。
- 选项、复选框数值仍然走黑字下移（那是原本的设计），只是不再影响标题和别的界面。

## 顺手修的
`RenderRecorder.end()` 之前只还原了 `autoPause`，没还原 `FlxG.fixedTimestep` 和帧率上限（渲染时被顶到 1200）。
如果渲染中途失败退出，整个游戏会一直跑在被改过的帧率/固定步长上。现在 `end()` 会把 `fixedTimestep = false`、`updateFramerate/drawFramerate` 复位到 `ClientPrefs.data.framerate`。

## 改动位置
- `patches/BaseOptionsMenu.hx.patch`
- `add/backend/RenderRecorder.hx`
