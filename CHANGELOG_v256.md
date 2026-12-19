# v256 — 修「开 hcc 后进出谱面编辑器，退出时回落成 json 全量加载」

## 现象与根因
- 编辑器里为了能编辑，`Song.loadFromJson()` 走的是 `editorLoad` 分支：**强制完整 Json.parse**，
  于是 `_song.notes` 是一整棵 sectionNotes 树。
- 按 ENTER 退出编辑器（直接进游戏）时，原版执行 `PlayState.SONG = _song;` 就把这棵完整树交给了 PlayState。
  此时 `ChartCache.active` 是 false、`isStubSong(SONG)` 也是 false（SONG 有音符），
  PlayState 里两条缓存重挂分支都不成立 → 直接拿 `SONG.notes` 逐颗生成。
- 对亿级谱面，这就是「开着 hcc 却按 json 全量加载」：内存爆、掉帧、进歌极慢。

## 修法
1. `ChartingState` 的 ENTER 退出分支：先把内存里的 `_song`（含未保存的编辑内容）写成 hcc 缓存
   （`backend.ChartCache.saveFrom(key, _song)`，key 与 `Song.loadFromJson` 的 cacheKey 同拼法：
   `formatToSongPath(song)/formatToSongPath(song[-难度])`），写入成功才置
   `ChartCache.stubJson/stubFolder` 和一次性标志 `forceReloadFromCache`。
   写失败（MODS_ALLOWED 关闭等）就保持原行为，仍用内存谱。
2. `ChartCache` 新增静态标志 `forceReloadFromCache`（默认 false）。
3. `PlayState.create`：新增一条优先分支——
   `forceReloadFromCache && stubJson.length > 0` → 记下 json 名/目录、`ChartCache.clear()`，
   再 `Song.loadFromJson(stubJson, stubFolder)` 重新装载。
   此刻 `FlxG.state` 已经是 PlayState，`inChartEditor()` 为 false，不会再走编辑器强制完整解析，
   于是直接命中刚写好的 hcc 表。

## 效果
- 编辑器里改完（甚至没点保存）按 ENTER 试玩：谱面走 hcc 表，亿级不再回落 json。
- 顺便把编辑器里的最新内容同步进了缓存文件，下次从 Freeplay 进同一首也命中新缓存。
- 没开 hcc 缓存时行为完全不变。

## 变更文件
- `add/backend/ChartCache.hx`
- `patches/PlayState.hx.patch`
- `patches/ChartingState.hx.patch`（新增）
- `.github/workflows/build-windows.yml`（加 apply ChartingState 补丁）
