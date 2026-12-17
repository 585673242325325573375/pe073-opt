# v245 — 统计面板：第 4 行字体与前三行统一 + 四行整体上移

- `createV243Panel()`（PlayState）：
  - 第 4 行 `Rendered/Skipped: …` 字号 20 → 28（与前三行相同，行高 24 → 32），描边仍为 1.25。
  - 整块面板上移 20px：底边距血条上沿由 10px 改为 30px
    （`top = healthBar.y - 30 - (32 * 4)`；上滚/下滚仍贴 `healthBar.y` 自动跟随）。
- 只出源码，不出编译包。
