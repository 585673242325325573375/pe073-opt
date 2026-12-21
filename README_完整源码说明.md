# PE073 v263.1 完整源码（已合并 · 自包含）

> 这份是**唯一底本**。以后任何对话、任何机器编译，都从这份出发，不要再靠「原版 0.7.3 + 分块补丁」现场拼。
> 合并日期：2026-12-21

## 一、它是什么

Psych Engine **0.7.3 原版底座** + **19 个 patch** + **29 个整文件替换** + **移动端资源/工具**，一次性合完，直接就是可编译工程。

| 来源 | 内容 | 落地位置 |
|---|---|---|
| Psych Engine 0.7.3 原版 | 129 个 .hx、Project.xml、assets（329 MB：songs/shared/videos/week_assets/fonts） | 根目录 |
| `patches/*.patch`（19 个，5369 行） | PlayState / ClientPrefs / OptionsState / Song / ChartingState / Rating / Alphabet / Controls / FreeplayState / 三个设置页 / MusicBeat* / Option / BaseOptionsMenu / FPSCounter / VisualsUISubState / Project.xml | 就地 patch |
| `add/**`（29 个 .hx） | ChartCache、NoteMultiplier、LiveRecorder、RenderRecorder、MemoryUtil、Lang、ClientPrefs、Note/StrumNote/SpNoteLayer/NoteSplash、MobileVirtualPad/MobileHitbox/TouchButton…、OptimizationSettingsSubState、RenderSettingsSubState、RecordSettingsSubState、MobileOptionsSubState、MainMenuState、TitleState、PauseSubState、CacheNamingSubstate、NumberInputSubstate、RecordSavePrompt | `add/<路径>` → `source/<路径>`（整文件覆盖） |
| `assets_mobile/**`（54 个） | `data/dpad/*.json`（LEFT_RIGHT、LEFT_FULL、UP_DOWN…）、`data/action/*.json`、`images/virtualpad/*.png` | `assets/mobile/**`（代码读的是字面路径 `assets/mobile/data/dpad/<名>.json`，必须是这个位置） |
| `fonts/vcr.ttf`（9.7 MB） | 大字库字体 | `assets/fonts/vcr.ttf` |
| `images/perfect*.png` | 判定图标 | `assets/mobile/images/` |
| `tools/` | hcc_conv.py、hcc_gui.py、两个 .bat、使用说明 | `tools/` |

合并后：**151 个 .hx，Project.xml 170 行，整包 379 MB**。

## 二、我做的两处必要修补（原分块包缺的）

1. **资源路径修正**：分块包里的 `assets_mobile/` 是 `assets/mobile/` 的展开名，直接铺到 `assets/` 根下是错的 —— 代码里 `MobileVirtualPad.loadLayout()` 写死 `'assets/mobile/data/$folder/$layoutName.json'`，放错位置虚拟按键布局就读不到。已统一成 `assets/mobile/`。
2. **Project.xml 补挂载**：原版 0.7.3 的 Project.xml 不声明 `assets/mobile`，lime 不会把它打进 `bin/assets/`。已在 `<assets path="assets/fonts" />` 后补一行 `<assets path="assets/mobile" />`。

## 三、v263.1 是什么功能

1. **假物量预演**：把 `Change Note Multiplier` 从「中途加分母」改成**开局即终值** —— 加载时 `times` × `entries` 双指针合并扫一遍，整首按倍率展开，算出假物量总数直接当分母；分子照常累加，两者始终同步。
   - 结果只放内存（`NoteMultiplier.fakeTotal`），不写 `.hcc`，缓存版本保持 v5/v6/v7，老谱面不用重转
   - 固定认 `mods/<mod>/data/<歌曲目录>/noteMultiplier.json`，与 `song.json` 同级；没有该文件就按真实物量，不做隐式回退
   - 时间戳是**毫秒**（和 events 一致），倍率串三种格式都认
2. **WR 模式**
3. **分块谱面 v6（HCC1）**：谱面拆「头 + 块表 + 块数据」，运行时只留当前块 + 预读块。开 hcc 缓存 = 1000 万颗/块，关掉 = 5 万颗/块；设置页开关，默认关。已知限制见 `README_分块v6.md`（跨块 carry 只做了数据层、预读只预读字节、首次转换仍需内存建全量表、关 hcc 的 5 万/块只管写 hcc 时）。

## 四、怎么编译（Windows）

依赖必须锁 0.7.3 那一套，用最新库会炸（flixel 6 把 `FlxSound` 挪走，flxanimate 直接 Type not found）：

```
haxelib install lime 8.1.2
haxelib install openfl 9.3.3
haxelib install flixel 5.6.1
haxelib install flixel-addons 3.2.2
haxelib install flixel-ui 2.6.0
haxelib install flixel-tools 1.5.1
haxelib install tjson 1.4.0
haxelib install hxCodec 2.6.0
haxelib install SScript 23.0.0
haxelib install hxcpp 4.3.2
haxelib install hxcpp-debug-server 1.2.4
haxelib install hxdiscord_rpc 1.2.4        # 不要用 git 版，API 对不上
haxelib git flxanimate https://github.com/ShadowMario/flxanimate dev
haxelib git linc_luajit https://github.com/superpowers04/linc_luajit master
```

```
haxelib run lime build windows -release
```

产物在 `export/release/windows/bin/`。

## 五、校验

```bash
sha256sum -c ../SHA256.txt
```

## 六、铁律

- 这份源码是**合并后的终态**，不要再对它重复 apply `patches/`（那些 patch 已经打进 PlayState 等文件里了，再打会冲突）。原始分块包另存于 `备份_v263_20261221/01_v263_1_源码_最新.zip`，只作历史参照。
- 改动请直接改 `source/`，改完重新出包；不要再回到「分块 + 多轮对话拼装」的路子。