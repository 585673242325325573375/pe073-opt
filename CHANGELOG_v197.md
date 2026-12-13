# v197 — 修复纯 json 下谱面编辑器不可用

## 根因

编辑器（ChartingState）打开时直接吃 `PlayState.SONG`。而 HCC 改造之后，`Song.loadFromJson()` 有三条路径会把 SONG 换成**占位谱**（section 都在，但 `sectionNotes` 全空，真正的音符在 ChartCache 的表里）：

- 有 hcc 缓存时走 `ChartCache.boot()`；
- 文件超过 8MB 时走 `loadFromJsonString()` 瘦身路径（这条**不看 hcc 开关**，纯 json 也会触发）；
- 编辑器内部「重新加载谱面」同样走上面两条。

编辑器拿到占位谱 = 一张空谱面：格子全空、放音符的位置对不上，保存时还会把空的 `sectionNotes` 原样写回 json —— 等于把谱面毁了。这就是「纯 json 用不了编辑器」。

## 修法

**1. 编辑器里强制完整解析**
`Song.loadFromJson()` 增加第三个参数 `forceRaw`，并且自动检测当前是否在编辑器（`inChartEditor()`，按 `FlxG.state` 的类名判断，避免 backend 反向 import states 产生循环依赖）。只要在编辑器里：

- 不查缓存、不 boot；
- 不走 8MB 瘦身路径；
- 不写缓存文件（否则会把编辑中的谱面固化进缓存）。

**2. 打开编辑器前先把 SONG 补全**
`PlayState.openChartEditor()` 里检查：如果 `ChartCache.stubJson` 有值且当前 SONG 是占位谱（`isStubSong()`），就用 `forceRaw` 按 json 完整重载一遍，再进编辑器。同时清掉 ChartCache 的表和 stub 标记，避免「测试播放」读到上一首的旧表。

**3. 大谱面提示**
编辑器强制完整解析时如果 json 超过 300MB，console 打一条 `[ChartEditor] 谱面 xxxMB，完整解析可能吃满内存`，提醒别在亿级谱面上硬开编辑器。

## 行为变化

- 纯 json 小谱面：编辑器正常，能编辑、能存。
- 有 hcc 缓存的谱面：进编辑器时自动改用 json 完整版，编辑结果不会被缓存覆盖。
- 编辑器「测试播放」：走完整谱面、普通模式（无分块表，超性能/跳读自动退化），这是预期行为。

## 改动文件
- `patches/Song.hx.patch`
- `patches/PlayState.hx.patch`