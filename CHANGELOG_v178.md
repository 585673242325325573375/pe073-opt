# v178 — 判定弹图 / 连击弹窗 / 全部音符 三项换页

## 变化
从 `Gameplay Settings` 里删掉三项，全部搬到 `Visuals and UI`（跟在「显示最高内存」后面）：

| 英文名 | 中文名 | 字段 |
|---|---|---|
| Rating Popup | 判定弹图 | `showRatingPopup` |
| **Combo Popup**（原 Combo Text） | **连击弹窗**（原「连击文字」） | `showComboText` |
| All Notes | 全部音符 | `showNotes` |

`Gameplay Settings` 页面现在直接以 `Safe Frames` 接在 `Bad Hit Window` 后面，三项原位置只留一行注释。

## 命名说明
显示名从 `Combo Text` / 「连击文字」改成 `Combo Popup` / 「连击弹窗」，
但**内部字段名仍是 `showComboText`**，没有跟着改。原因是 `ClientPrefs` 走反射存档，
改字段名等于把所有人旧存档里这一项的开关状态丢掉（会回到默认值）。
以后要改名再单独做存档迁移，不在这一版里动。

## 顺手清理
`Lang.hx` 里 `gs_rating_popup` / `gs_combo_text` / `gs_all_notes` 三条 `case` 词条已经没有引用了，
保留不删（无害，万一以后要搬回去还能用）。

## 改动位置
- `patches/GameplaySettingsSubState.hx.patch`：删三块 Option
- `patches/VisualsUISubState.hx.patch`：加三块 Option（英文原文，走 `Lang.tr` 查表）
- `add/backend/Lang.hx`：加三条英文原文 → 中文的 MAP 词条
