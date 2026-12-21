# PE073 分块谱面（HCC1 v6）源码说明

## 一句话
谱面不再整份塞进内存，改成「头 + 块表 + 块数据」，运行时只留当前块 + 预读块。
块大小随 hcc 开关走：**开 hcc 缓存 = 1000 万颗/块，关掉 = 5 万颗/块**，设置页有开关（**默认关闭**，需要时手动开）。

## 改了哪些文件
1. `add/backend/ChartCache.hx`
   - 新增 v6 写盘 `writeChunked()`：头之后写块表，再逐块写 12B/颗，边写边回填块表偏移（不建第二份全量内存）。
   - 新增 v6 读盘：只读头 + 块表，然后 `loadBlock(0)`；`times/susLens/packs` 在分块态为 null。
   - 新增访问器 `T(i)/S(i)/P(i)`：越界自动换块（`blockOf` 块级二分 + `ensure`）。
   - 新增 `upperBound(from,tEnd)`：块内二分，不整表扫。
   - 新增 `prefetch(b)`：后台线程把下一块**原始字节**读进内存，切块时省一次磁盘 IO。
   - v5 老文件照旧可读（`chunked=false` 走原路径），已有 `mods/cache/*.hcc` 不用重转。
2. `add/options/OptimizationSettingsSubState.hx`
   - 新增「分块谱面（v6）」开关，写 `ClientPrefs.data.chunkCache`，默认 **false**（关闭时行为与改动前完全一致，仍写/读 v5 整份格式）。
   - 新增「跨块长条修复」开关，写 `ClientPrefs.data.chunkCarry`，默认 **true**。关掉后写盘时整段跳过 carry 扫描：不写 carry 区、不做 20 万颗回看，代价是跨区 hold 无法补回。
3. `.github/workflows/build-windows.yml`
   - 新增 `Chunked chart (v6) wiring` 步骤：
     - 把 `PlayState.hx` 里 `ChartCache.times[]/packs[]/susLens[]` 全量替换成 `T()/P()/S()`；
     - 给 `spUpperBoundFrom` 插一行 `if (ChartCache.chunked) return ChartCache.upperBound(from, tEnd);`；
     - 给 `ClientPrefs.hx` 注入 `public var chunkCache:Bool = true;`。
   - 这样不用改 `.patch` 的行数，避免 patch 冲突。

## 文件格式（v6）
```
magic 'HCC1' | ver=6
元信息 … types … sections（与 v5 完全一致）
totalNotes:Int64
blockSize:Int32
blockCount:Int32
块表 blockCount × { firstTime:Int32, base:Int32, count:Int32, carryCount:Int32, offset:Double }   // 24B/块
块数据 每块先放 carryCount 条 carry（跨块长条的头），再放 count 条正式 note，均为 { time, susLen, pack }
```

## 内存与磁盘
- 1 亿颗：整体仍 1.2GB 数据，但峰值常驻 ≈ 2 × 块。10M 块 ≈ 500–600MB；50k 块 ≈ 2–5MB。
- 块表开销：1 亿 / 5 万 = 2000 块 × 20B = 40KB，可忽略。
- 块大小按「颗数」切，长条尾巴暂未做跨界复制（见下）。

## 已知限制（这版先跑通，不藏）
1. 跨块长条已经补进格式（carry 区），但那只是**数据层**：正常从头播放时，长条在游标越过边界之前就已经实例化成 Note 物体，尾巴跟着头一起建，不会断；
   carry 区是给「中途开播 / 往后跳游标（超级性能模式丢过线音符）」准备的，PlayState 侧还要加一行补挂调用才真正生效（下一版接）。
2. 预读只预读字节，**解析仍在主线程**：10M 块切换时约 200–400ms 卡顿；50k 块 2–5ms 无感。下一步把解析也丢线程。
2b. 窗口现在是**当前块 + 上一块**两块：结算指针回看上一块不用再读盘，也不会在两块之间来回抖。
3. 写盘时机仍要先在内存建一份 12B/颗的全量表（1 亿 ≈ 1.2GB），所以**首次转换仍需要足够内存**；常驻播放不受影响。
4. `diagClusters()` 在分块态直接跳过（避免拿 null 数组）。
5. 关 hcc 时的 5 万/块只作用于「写 hcc 时」；纯 JSON 直读路径（不吃 hcc）还没接分块，属于下一版。

## 怎么验证
1. 进设置 → 优化 → 把「分块谱面（v6）」打开（默认是关的）；
2. 打开一张已有 hcc 的谱（v5 会走老路径），重新转一次 → 生成 v6；
3. 看 `mods/cache/<folder>__<song>/<label>.hcc` 大小是否与老文件接近（应略大几十 KB）；
4. 进歌，HUD 总物量、百分比、NPS 应与原来一致；`diag_convert.txt` 里会多出 `chunked=10000000`。
