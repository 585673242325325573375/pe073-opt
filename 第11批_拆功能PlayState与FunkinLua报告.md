# 第 11 批：拆功能 —— PlayState + FunkinLua（含顺带完成的 4 项拆分）

本批只出源码，不编译。

---

## 一、本批做了什么

### 1. `states/PlayState.hx` 换成 1.47 版

| 项目 | 0.7.3 版 | 1.47 版（已换入） |
|---|---|---|
| 行数 | 3566 | 6778 |
| 舞台系统 | 单 stage | `stages` 多舞台数组 |
| 判定/计分 | 0.7.3 逻辑 | 5 档评价 + JSE ratingMod |
| Lua 钩子 | 基础 | 全量 callOnLuas 链 |

替换后自动补 23 个 import（Bar、Main、EtternaFunctions、Section、NoteSplash、Screenshot、HealthIcon、CreditsPopUp、AttachedSprite、StrumNote、SustainSplash、PauseSubState、VideoSprite、Popup、ModchartSprite、DebugLuaText、GameOverSubstate、Song、Highscore、WeekData、HiddenProcess、Character、NoteGroup）。

**连带补齐**：
- `ClientPrefs` 补 65 个字段（63 个 `ClientPrefs.xxx` + 2 个顺带），Bool/String/Float/Int 全带静态影子，ClientPrefs 现 815 行
- `PauseSubState.botplayLockout` 静态字段
- `objects.Character.Boyfriend` 类（29 行，PlayState 直接 `new Boyfriend(...)`）

### 2. `psychlua/FunkinLua.hx` 换成 1.47 版

| 项目 | 0.7.3 版 | 1.47 版（已换入） |
|---|---|---|
| 行数 | 1758 | 3558（拆分后） |
| Lua 函数注册 | 分散在 ExtraFunctions 等 | 主文件 + DeprecatedFunctions 分层 |
| 子状态/调试文本 | 独立文件 | 1.47 内联了 4 个类 |

替换后自动补 11 个 import（Highscore、StoryMenuState、MainMenuState、Song、GameOverSubstate、FreeplayState、PauseSubState、WeekData、Character、CoolSystemStuff、StrumNote）。

### 3. 顺带完成拆分 4 项（1.47 内联类 → 独立文件）

1.47 的 `FunkinLua.hx` 在文件尾部内联了 4 个类，与工程 `psychlua/` 下同名独立文件**会重复定义**，必须剪开：

| 内联类 | 1.47 行号 | 处理结果 |
|---|---|---|
| `ModchartSprite` | 3542 | 独立文件保留 **0.7.3 全量版（含 playAnim/addOffset）+ 补 `wasAdded` 字段** |
| `DebugLuaText` | 3555 | 独立文件用 **1.47 版（3 参构造）+ 加无参构造与空值兜底**，兼容两代调用 |
| `CustomSubstate` | 3575 | 独立文件保留 **0.7.3 全量版 98 行**（1.47 只有 34 行，是精简版） |
| `HScript` | 3610（`#if hscript`） | 独立文件用 **1.47 版（hscript 库 Parser/Interp）**，66 行 |

FunkinLua 尾部改为 4 条 typedef 别名，保证 `FunkinLua.DebugLuaText` 这类模块内点访问仍可解析。

> **HScript 为什么必须换成 1.47 版**：0.7.3 的 HScript 是 SScript(tea) 实现（`executeCode`/`executeFunction`），没有 `parser` 静态字段；1.47 的 FunkinLua 用 `HScript.parser.parseString(...)`。两套库不同源，混用必炸。已同步在 `hmm.json` 加 `hscript` 依赖（现 18 个依赖）。

### 4. `states/ModsMenuState.hx` 换成 1.47 版（1.47 自足）

| 项目 | 0.7.3 版 | 1.47 版（已换入） |
|---|---|---|
| 行数 | 1026 | 776 |
| mod 列表 UI | 旧版 bmp 背景 + bgButtons | 新列表 + 元数据（内联 `ModMetadata` 类） |
| 0.7.3 独有成员 | 88 个 | 全部零外部引用，可安全丢弃 |

import 全通过，内联 `ModMetadata` 无重名冲突。

### 5. `options/ControlsSubState.hx` —— 判定保留 0.7.3 原版

1.47 版 346 行（重写为 `keysArray`/`grpInputs` 结构），依赖 `PlayerSettings` 存储体系；工程键位走 `Controls.instance`，而 `PlayerSettings` 你已明确不搬空壳 → 硬换会断链。0.7.3 版 524 行功能完整可用，键位读写已经接上 1.47 输入体系，判定保留。

---

## 二、验证结果（静态扫描，本机无 Haxe）

| 检查项 | 结果 |
|---|---|
| 全局 `Class.member` 严格扫描 | **1 处**，`TitleState.onlineVer`（`UpdateState.hx:295` 是注释，误报）→ **实际缺口 0** |
| 0.7.3 PlayState 独有成员（87 个）外部引用 | **0**，换版无成员缺失风险 |
| 0.7.3 FunkinLua 独有成员（21 个）外部引用 | **0** |
| 0.7.3 ModsMenuState 独有成员（88 个）外部引用 | **0** |
| 重复类名 / 重复文件名 | **无** |
| 括号平衡 | FunkinLua 0/0、ModsMenuState 0/0、Paths 与 PlayState 的差值与 1.47 原版一致（`'${...}'` 插值伪影） |
| import 目标存在性 | 全通过（`import utils.*`/`objects.*` 是 1.47 原有的包通配，合法） |

工程规模：**188 个 .hx / 65696 行**（上批 61008 行）。

---

## 三、迁移清单进度

| 类别 | 条目 | 状态 |
|---|---|---|
| 照搬 | 45 | ✅ 全部完成 |
| 轻改 | 24 | ✅ 全部完成 |
| 适配 | 20 | ✅ 全部完成 |
| 拆功能 | 12 | ✅ 11 完成 + 1 判定保留（ControlsSubState） |
| 归位 | 60 | ✅ 全部完成 |
| 写壳 | 21 | ✅ 核验无需改动 |
| 拆分 | 6 | ⏳ **4 完成**（CustomSubstate / DebugLuaText / HScript / ModchartSprite），**2 未做**（Rating / DialogueCharacter） |
| 保留 | 1 | ✅ |

**187 / 189 = 98.9%**

---

## 四、剩余 2 项（下批可做）

| 项 | 1.47 源 | 目标 | 说明 |
|---|---|---|---|
| `Rating.hx` | `Rating.hx`（1.47 根目录） | `backend/Rating.hx` | 从 1.47 的 `Conductor.hx` 里把 `Rating` 类拆出来独立成文件 |
| `DialogueCharacter.hx` | `DialogueCharacter.hx` | `cutscenes/DialogueCharacter.hx` | 从 1.47 的 `DialogueBoxPsych.hx` 里拆出对话角色渲染类 |

这两项都是「1.47 内联在某模块里 → 拆成独立文件」，与本批做的 4 项拆分是同一手法，风险低。

---

## 五、已知未验证项（沿用前批声明）

1. **本机无 Haxe**（`haxe --version` = 127），全程静态扫描，从未真实编译。
2. `hmm.json` 依赖版本号仍未锁定（18 个依赖）。1.47 要求 lime 8.1.3 / openfl 9.3.3 / flixel git 5.6.2 / flixel-ui 2.6.1 / flixel-addons 3.2.3。
3. `Project.xml` 未检查 `--macro allowPackage('flash')`、`include('my.pack')`。
4. 归位簇 C 的 8 个引擎覆盖类（`flixel/FlxGame.hx` 等）与 flixel/openfl 版本兼容性仍未验证 —— 编译时若报引擎内部 API 错，优先怀疑这批。

---

## 六、文件清单（本批改动）

**替换（4 个）**
- `source/states/PlayState.hx`（3566 → 6778 行）
- `source/psychlua/FunkinLua.hx`（1758 → 3558 行）
- `source/states/ModsMenuState.hx`（1026 → 776 行）
- `source/psychlua/HScript.hx`（490 → 66 行，换 1.47 hscript 实现）

**恢复/合并（3 个）**
- `source/psychlua/CustomSubstate.hx`（98 行，0.7.3 全量）
- `source/psychlua/ModchartSprite.hx`（25 行，0.7.3 + `wasAdded`）
- `source/psychlua/DebugLuaText.hx`（23 行，1.47 + 无参兼容）

**补成员（2 个）**
- `source/backend/ClientPrefs.hx`（+65 字段，现 815 行）
- `source/backend/Paths.hx`（+`ignoreModFolders`，供 ModsMenuState 用）

**配置（1 个）**
- `hmm.json`（+`hscript`，18 依赖）

**备份**
- `_原始备份/PlayState_0.7.3_第10批前.hx`
- `_原始备份/ModsMenuState_0.7.3_第11批前.hx`
