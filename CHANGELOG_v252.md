# v252 — 修「击中的Note」在普通模式手打时一直是 0

## 问题
- 左侧明细第一行 `击中的Note: x/总数 (y%)` 的手打数字取自 `songHits`。
- `songHits` 只在 `popUpScore()` 的 `if(!practiceMode){ if(!note.ratingDisabled){ songHits++; ... } }`
  里自增 —— 开练习模式（或谱面音符关了评级）时永远不加，所以「明明打中了还是 0」。

## 修复
- 新增 `v252Hits`：我方命中独立计数。
  - `goodNoteHit()` 命中确认后（过了 Hurt Note 分支、非长条段）`v252Hits++`；
  - `keyPressed()` 里再兜一次：`goodNoteHit` 没加上就补，保证按键命中必记。
- HUD 第一行手打显示 `max(v252Hits, songHits)`，bot 仍显示 `songHits`；练习模式下现在也会正常涨。
- 分母兜底：`notesPlayerTotal <= 0` 时依次退到 `ChartCache.total` / `songNotes`，避免出现 `x/0 (0%)`。
- 成绩记账（songHits / songNotes / 判定 / 分数）完全不动，只改显示口径 + 独立计数。

## 变更文件
- `patches/PlayState.hx.patch`
