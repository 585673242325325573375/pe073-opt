# v246 — 统计面板第 4 行文字随语言本地化

- `add/backend/Lang.hx` → `hud('render_skip')`：英文 `Rendered/Skipped: `，中文 `渲染/跳过: `。
- `PlayState.updateV243Panel()`：第 4 行前缀改用 `Lang.hud('render_skip')`，开启中文时显示
  「渲染/跳过: 当前渲染/当前跳过/最大渲染/最大跳过」，英文时保持原样 `Rendered/Skipped: …`。
- 前三行是纯数字，不受语言影响。
- 只出源码，不出编译包。
