# v243 — 血条正上方统计面板（三行 NPS + Rendered/Skipped，双开关，默认关）

## 需求
- 在血条正上方居中叠一块统计面板（位置已按示意图确认）：
  - 第 1 行：对手 NPS（当前/最大）——照搬 `oppChartNPS` 的 `spOppNpsCur` / `spOppNpsMaxF`
  - 第 2 行：我方 NPS（当前/最大）——照搬 `chartNPS` 的 `spNpsCur` / `spNpsMaxF`
  - 第 3 行：两者相加（当前/最大）
  - 第 4 行：`Rendered/Skipped: 当前渲染/当前跳过/最大渲染/最大跳过`
- 两个独立开关（界面设置 → Visuals and UI，默认都关）：
  - `showNpsPanel`：控制前三行 NPS
  - `showRenderStats`：控制第 4 行 Rendered/Skipped
- 只出源码，不出编译包。

## 实现
1. `add/backend/ClientPrefs.hx`：新增 `showNpsPanel = false`、`showRenderStats = false`。
2. `add/backend/Lang.hx`：新增 `opt_nps_panel(_desc)`、`opt_render_stats(_desc)` 中英文案。
3. `patches/VisualsUISubState.hx.patch`（界面设置）：在「无着色器渲染」下方加入两个 bool 选项。
4. `patches/PlayState.hx.patch`：
   - `createV243Panel()`：4 个居中的 `FlxText`（vcr.ttf、白字黑描边 1.25，加入 `uiGroup`/camHUD）。
     位置：整块底边贴在 `healthBar.y` 上沿（上滚 0.89H、下滚 0.11H 自动跟随）：
     第 1 行 y = healthBar.y - 10 - (32*3+24)，每行步进 32，第 4 行 20 号字占最后 24 像素。
   - `updateV243Panel()`：每帧在 `updateNativeHUD()` 里更新（放在 `hudTexts.length < 12` 提前返回之前）：
     - 前三行显示 `Std.int(cur) + '/' + Std.int(max)`，第三行 = 两侧当前相加 / 两侧相加的历史最大 `v243SumMax`
       （`v243SumMax` 在每帧 NPS 计算后更新，取 `spNpsCur + spOppNpsCur` 的历史最大）。
     - 第 4 行只在 `showRenderStats && !hideHud` 时统计：
       - 当前渲染 `spCountRenderedNotes()`：`notes` 组里 `exists && alive && visible` 的 Note 数，记历史最大。
       - 当前跳过：`v243SkipFrame` 每帧清零，累加自 `spJumpSpawn` 抽样丢弃（`span - builtCnt`）与
         `spDropPassedNotes` 过线丢弃（`idx - cursor`），记历史最大。
     - `hideHud` 时两个面板都隐藏；文本有变化才写，避免每帧拼串。
   - 不新增任何对 `ChartCache.times/packs/susLens` 的访问，不受 CI 正则改写影响。
