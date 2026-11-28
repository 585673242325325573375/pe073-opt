# Psych Engine 0.7.3 优化补丁包（源码版 v2）

面向超大物量谱面（千万级 note）的最小改动补丁。**不克隆工程，只改 4 个原文件 + 新增 3 个文件。**

## 一、内容

```
patches/
  ClientPrefs.hx.patch     # 加 disableGC / hideOverlapped / lang 三个字段
  OptionsState.hx.patch    # 菜单加 "Optimizations" 入口
  PlayState.hx.patch       # 进谱关 GC、退出恢复、重叠音符不绘制、bot 偏移记 0
  FPSCounter.hx.patch      # FPS 文本加 [No GC] 标记
add/
  backend/MemoryUtil.hx            # 新增：GC 开关（cpp.vm.Gc + cpp.NativeGc 同时关）
  backend/Lang.hx                  # 新增：中/英双语（只服务设置页）
  options/OptimizationSettingsSubState.hx   # 新增：优化设置页
```

## 二、移植步骤

1. 取 Psych Engine **tag 0.7.3** 源码。
2. 在源码根目录执行：

```
git apply --whitespace=nowarn patches/ClientPrefs.hx.patch
git apply --whitespace=nowarn patches/OptionsState.hx.patch
git apply --whitespace=nowarn patches/PlayState.hx.patch
git apply --whitespace=nowarn patches/FPSCounter.hx.patch

cp add/backend/MemoryUtil.hx              source/backend/
cp add/backend/Lang.hx                    source/backend/
cp add/options/OptimizationSettingsSubState.hx source/options/
```

3. 依赖必须锁 0.7.3 的版本，用最新库会炸（flixel 6 把 `FlxSound` 从 `flixel.system` 移走，flxanimate 直接报 Type not found）：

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
haxelib install hxdiscord_rpc 1.2.4      # 不要用 git 版，API 对不上
haxelib git flxanimate   https://github.com/ShadowMario/flxanimate dev
haxelib git linc_luajit  https://github.com/superpowers04/linc_luajit master
```

4. 编译（**不要**执行 `haxelib fixrepo`，新版 haxelib 已无此命令）：

```
haxelib run lime build windows -release
```

## 三、补丁做了什么

| 项 | 行为 | 生效位置 |
|---|---|---|
| 禁用垃圾回收 | 进谱时 `MemoryUtil.disable()`，`endSong`/`destroy` 里 `enable(true)` 恢复；FPS 显示 `[No GC]` | Options → Optimizations 勾选 |
| 重叠音符隐藏 | 同轨道、与上一个已绘制音符的 y 距离小于阈值则不绘制；0 = 关闭；按 24 槽的轨道索引，最大支持到 12 键也不越界 | 同页滑条 0–50px |
| bot 不做误差计量 | botplay 时**完全不计算** `strumTime - songPosition`，也不调用 `judgeNote`，直接取 `ratingsData[0]`（Sick，偏移 0）；飘字、Sick 显示、Combo 全部保留 | 自动（`cpuControlled` 为真时） |
| 中英双语 | 仅翻译本设置页的标题与描述，默认中文 | 同页第一项 |
| 角色动画 | **保持原版**，botplay 也照常播放唱歌动画 | — |

注意：0.7.3 原版在 `cpuControlled` 下本来就不给分（`if(!practiceMode && !cpuControlled)`），所以 bot 下 Score 不涨、Combo 照常累加，这不是本补丁造成的。

## 四、未移植

`limitNotes`（同屏物量上限）、`betterRecycle`、`fastSort`、`skipSpawnNote`、`processFirst`、`breakTimeLimit` —— 这些要重写 note 生成/回收系统，属第二阶段。

## 五、已知风险

- 关 GC 后内存只增不减，16GB 机器跑 2000 万 note 谱会 `bad_alloc` 闪退。
- 重叠隐藏只是省渲染开销，不改变判定与物量统计。
- 本包未编译验证（云端 Linux 无 MSVC）；补丁本身已逐份 `git apply --check` 通过。
