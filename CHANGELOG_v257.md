# v257 — 编辑器直接编辑 .hcc（打开 hcc、保存 hcc），不再走 json

## 需求
- 开 hcc 时，谱面编辑器应直接打开 hcc 内容并直接编辑，保存出来的也是 hcc。
- 否则「进编辑器 → 退出 → 回落 json」这个问题的根源（编辑器只有 json 树这一种数据源）一直存在。

## 实现
1. `ChartCache.songObjectFromTable()`：把当前内存表**反向构造成 SwagSong**（完整 sectionNotes）。
   - pack 解码：lane=bit0-2、type=bit3-12、mustPress=bit13、gf=bit14、sec=bit15-24、亚毫秒=bit25-31；
   - `d = lane + (mustPress == mustHitSection ? 0 : 4)`，与 `saveFrom()` 的拆分逻辑严格互逆；
   - **节的归属按 startTime 时间轴二分**（`secIndexForTime`），不用 pack 里的 secIdx ——
     那个只有 10bit，`saveFrom()` 会把 >1023 的节全压到 1023，亿级谱面直接退化成「全部堆在最后一节」；
   - 上限 `EDIT_MAX = 3000000` 颗（树约 450MB），超过返回 null，编辑器自动退回 json 路径。
2. `ChartCache.saveFrom()`：写分节时若 `startTime` 为空/0，按「上一节 start + 节长 × step」**补出有效时间轴**，
   否则编辑器保存出来的 hcc 时间轴全 0，上面那套按时间反推就没法用。
3. `ChartingState`：
   - `create()` 里调 `tryUseHccEdit()`：开着 hcc 时（表没装就按歌名/难度 `boot` 一次）用
     `songObjectFromTable()` 顶掉 `_song`，**完全不读 json、不 Json.parse**；
   - `saveLevel()`：hcc 编辑模式直接 `saveFrom` 写回 `.hcc`，不弹「另存为 json」对话框；
     **同时静默同步一份 json**（`Paths.json(key)`），避免关掉 hcc 后读到旧数据；
   - `autosaveSong()`：hcc 编辑模式下 >30 万颗跳过字符串自动存档（一次 stringify 几百 MB，纯卡）。
4. 退出编辑器进游戏仍走 v256 的 `forceReloadFromCache`，此时缓存里就是刚保存的内容。

## 边界与风险
- hcc 编辑上限 300 万颗；超过时 trace 提示并退回原 json 路径（**亿级谱面仍然不适合用编辑器全量编辑**，
  这是树结构的物理上限，要真正支持得把编辑器改成「按节窗口/表驱动」）。
- 分块缓存（chunked）下表不在内存，`songObjectFromTable()` 返回 null，编辑器退回 json。
- 本次只出源码，未编译验证。

## 变更文件
- `add/backend/ChartCache.hx`
- `patches/ChartingState.hx.patch`
