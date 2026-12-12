# v170 — 详细结果显示（左侧栏）开关

## 新增设置项

位置：`Options → Visuals and UI（视觉效果与界面）`，紧跟在 `Hide HUD` 后面。

- **详细结果显示（左侧栏）** / `Detailed Results Display`
- 类型：开关，**默认关闭**
- 字段：`ClientPrefs.data.showDetailHud`
- 关闭时：左侧整列（Hits、Combo、Perfect/Sick/Good/Bad/Shit/Miss、NPS、对手 Hits/NPS）全部不显示；
  同时**不做逐颗物量统计**，省掉缓存态每帧 5 万次 packs 扫描。
- 开启时：与之前完全一致，左上角照常显示整列明细，底部那行（Score / Combo / Miss / NPS / Rating）不受影响，两种状态都显示。

## 实现要点

- `patches/VisualsUISubState.hx.patch`（新增补丁文件）：在 `Visuals and UI` 里插入选项。
- `patches/ClientPrefs.hx.patch`：新增 `showDetailHud:Bool = false`，跟随现有存档读写。
- `patches/PlayState.hx.patch`：
  - `createNativeHUD()` 的 12 个 `FlxText` 可见性由 `!hideHud` 改为 `!hideHud && showDetailHud`；
  - `updateNativeHUD()` 新增 `sideOn` 判断，左侧 12 行文本的整体拼接与写入被包在 `if (sideOn)` 里；
  - 物量统计循环追加 `sideOn` 条件，关闭时不再每帧扫 5 万条 `packs`；
  - 底部 Score 行（`scoreTxt`）逻辑完整保留，不因关闭左侧栏而消失。
- `add/backend/Lang.hx`：补中文词条「详细结果显示（左侧栏）」与说明。
- `.github/workflows/build-windows.yml`：新增应用 `VisualsUISubState.hx.patch` 的步骤，触发标记更新为 v170。

## 说明

- 与 `Hide HUD` 的关系：两者是「与」。`Hide HUD` 打开时，即使详细结果显示开着也不显示（保持原版语义）。
- 选项只在主菜单设置里生效，进歌后读取一次；不会在游玩中实时切换。