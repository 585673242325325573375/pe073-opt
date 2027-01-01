# v325 多 K：1–3K 与 5–9K 用 EK 白底字母箭头 + 按列顶点染色（无着色器）

（v322 把 5–9K 纳入 EK 摆法 → v323 把 1–3K 也纳入 → v324 补长条尾段退回 → v325 加「无着色器逐列染色」。
4K 与 ≥10K 始终未动。）

## v325 新增：白底图集 + 顶点色染色（不需要着色器）

- 贴图换成 EK 的「白底版」（A–J 箭头 / press / confirm / hold / arrowLEFT~CIRCLE 全抽掉颜色），
  由引擎用 `FlxSprite.color` 按列乘色，效果等同原版 0.7.3 的 RGB 染色，但没有 shader 开销、不影响合批。
- 颜色取 `ClientPrefs.arrowRGB[d][0]`（原版上下左右主色：紫 C24B99 / 青 00FFFF / 绿 12FA05 / 红 F9393F），
  `d = MultiK.singDir(lane)`，所以颜色跟着该 K 的「列→方向」表走（9K = 紫 青 绿 红 绿 紫 青 绿 红）。
- 关键点：**颜色不能烤进 PNG**。同一个字母在不同 K 下方向不同（B 在 8K 是「上」、在 9K 是「下」），
  烤死就会错色，只能运行时按列染。
- 没挂 `-mk` 图集时 `color` 会被还原成白色，chip 那套自带颜色的贴图不受污染。


参考实现：`dopadream/FNF-PsychEngine-EKPlus`（source/Note.hx、source/StrumNote.hx、source/PlayState.hx）。
只搬「怎么排」，**单键尺寸一律不动**，仍是我们的 4/n（n<4 就是正常大小）。

## 一、档位划分

| 键数 | 走哪套 |
|---|---|
| 1K / 2K / 3K | EK 摆法（列字母、接键帧、演唱方向、中缝、整组偏移 = EK 的 Note.xtra） |
| 4K | 原版那套，不变（开多 K 时也只是 chip + 无着色） |
| 5K – 9K | EK 摆法（列字母、接键帧、演唱方向、中缝、列距微叠 = EK 的 Note.lessX） |
| ≥10K | 完全沿用 v321：chip 九色 + 强制无着色 + 4/n 贴合铺满原四列 |

## 二、逐 K 对照（照 EK 的 keysShit / lessX / xtra / separator）

| K | 列字母（左→右） | 接键静态帧 | 演唱方向 | 中缝 | 列距微叠 | 整组右推 |
|---|---|---|---|---|---|---|
| 1K | E | **SPACE** | U | 0（无右半边） | 0 | +150 |
| 2K | A D | L R | L R | 0 | 0 | +89 |
| 3K | A E D | L **SPACE** R | L U R | 1 | 0 | 0 |
| 5K | A B E C D | L D **SPACE** U R | L D U U R | 2 | 0 | 0 |
| 6K | A C D F B I | L U R L D R | L U R L D R | 2 | 8px | 0 |
| 7K | A C D E F B I | L U R **SPACE** L D R | L U R U L D R | 2 | 7px | 0 |
| 8K | A B C D F G H I | L D U R L D U R | L U D R L D U R | 3 | 8px | 0 |
| 9K | A B C D E F G H I | L D U R **SPACE** L D U R | L D U R U L D U R | 3 | 8px | 0 |

- 「中缝」= EK 的 `Note.separator`（中滚时这一列**之后**算右半边；我们调用点是 `>=`，故内部返回 `separator + 1`）。
- 「整组右推」= EK 的 `Note.xtra`（1K 150 / 2K 89 / 3K 起 0）。**3K 因此不再像 v321 那样居中，而是像 EK 一样左对齐**；要保留居中，就把 `StrumNote.postAddedToGroup()` 里对 1–3K 的 `ekXtra()` 换回 `centerShift()`。
- EK 的 `Note.posRest`（5K 25 / 6K 32 / 7K 46 / 8K 52 / 9K 60）仍未启用：那是给它「列距 = 自己缩放后的箭头宽、整组比原四列更宽」回中用的，我们整组恒等于原四列，套上会整体偏。`EK_POSREST` 在代码里留档。

## 三、尺寸（明确不动）

- 口径仍是 `MultiK.arrowScale() = n < 4 ? 1.0 : 4.0 / n`；
- 设置点只有两处：`StrumNote.reloadNote()` 与 `Note.loadNoteAnims()` 的 `setGraphicSize(... * 0.7 * MultiK.arrowScale())`（像素皮肤走 `daPixelZoom * arrowScale`）；
- 1–3K 就是 1.0（正常大小），5–9K 是 4/5…4/9，≥10K 是 4/10…；
- 唯一跟着变的是**列距**（箭头中心间距）：5–9K 再叠 EK 的 lessX（6K 8 / 7K 7 / 8K 8 / 9K 8 像素），1–3K 不叠。

## 四、想要 EK 那种字母贴图：放一个 `-mk` 图集

把**白底版**图集放到 `assets/images/noteSkins/NOTE_assets-mk.png` + `.xml`（有 mods 就放 `mods/<mod>/images/noteSkins/`）。原色版也能跑，但染完会偏暗，建议用白底版。
存在时 1–3K / 5–9K 自动改用它；不存在则继续用 chip 九色，保证任何情况下都能看清列。

需要的帧名（与 EK+ 一致，A–J 每列一套）：箭头 `X0000`、按下 `X press`（帧名实际是 `X press0000…`）、确认 `X confirm0000…`、长条中段 `X hold0000`；
尾段 `X tail` 在 EK 的图集里其实不存在，引擎会退回用 `X hold` 那一格（v324 加的回退）；
接键静态帧 `arrowLEFT` / `arrowDOWN` / `arrowUP` / `arrowRIGHT` / `arrowSPACE`（中缝列）/ `arrowCIRCLE`（EK 的 10K 用）。

> 多 K 仍强制无着色器：`arrowLEFT` 这类灰底帧不会被染色，接键列是灰的、颜色在音符字母上——这就是 EK+ 的观感。想让接键也分色，把 `arrowSPACE` 等直接做成带色的图即可。

## 五、键位提醒（1–3K）

判定/输入仍沿用原版四项 `note_left/down/up/right` 的前 n 项（`MultiK.laneBinds()` 对 n≤4 的既有规则）：
1K 只有「左」有效，2K 是「左 / 下」，3K 是「左 / 下 / 上」。
想让 1–3K 吃全部方向键（任意一颗都算命中），要另改 `keysCheck` 的 n≤4 分支，本版没动。

## 六、改到的文件

- `backend/MultiK.hx`：`EK_LETTERS` / `EK_STRUM` / `EK_ANIM` / `EK_OVERLAP` / `EK_XTRA` / `EK_SEPARATOR` / `EK_POSREST`；
  `ekPlacement()`（1–3K、5–9K，排除 4K）、`ekOverlap()`、`ekXtra()`、`lanePitch()`、`separatorIndex()`、`letterFor()`、`strumName()`、`skinPostfix()`、`letterSkin()`；`singDir()` 查 EK 表；`checkSkin()` 顺带测 `-mk` 图集。
- `objects/Note.hx`：`getNoteSkinPostfix()` 走 `MultiK.skinPostfix()`；`loadNoteAnims()` 支持字母帧；长条对位吃 `lanePitch()`。
- `objects/StrumNote.hx`：`postAddedToGroup()` 列距 `lanePitch()` + `ekXtra()`；`reloadNote()` 支持 `arrowSPACE/arrowCIRCLE` + 字母 press/confirm。
- `states/PlayState.hx`：三处中滚分界改用 `MultiK.separatorIndex()`。
- `objects/NoteSplash.hx`、`objects/SustainSplash.hx`：喷溅对位改 `lanePitch()`。
- v325：`backend/MultiK.hx` 加 `laneTint(lane)`；`objects/Note.hx` 加 `applyLetterTint()`（`defaultRGB()` 与 `reloadNote()` 末尾各调一次）；`objects/StrumNote.hx` 加同名方法并在 `postAddedToGroup()` 调。
