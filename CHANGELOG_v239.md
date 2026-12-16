# v239 — 暂停界面汉化（中文模式）

## 先算清楚的三件事
1. **数组不能翻**：`menuItems` 里的英文同时是逻辑 key —— `update()` 里靠 `case 'Skip Time'`
   `case 'Toggle Practice Mode'` 分支，切换难度时靠 `menuItems == difficultyChoices` 判断。
   所以翻译只做在**显示这一层**，数组本身一个字不动。
2. **不能靠位图字体**：菜单项是 `Alphabet`（FNF 的位图字母表，只有拉丁字形）。
   中文得走 `Alphabet` 已有的中文兜底——逐字符用 TTF 画。构建时 `..\fonts\vcr.ttf`
   会影响 `assets/fonts/vcr.ttf`（那个是 9.7MB 的中文版），所以中文能画出来。
3. **`zhFontAll` 是全局静态**：设置界面会把它置 true / 离开置 false。
   从暂停里进设置再回来，它会被复位 —— 所以在 `update()` 里每帧补一次，`destroy()` 里再复位。

## 改了什么
- `Lang.pauseLabel(s)`：只负责「显示成什么」。中文下 Resume→继续、Restart Song→重新开始、
  Change Difficulty→切换难度、Options→设置、Exit to menu→退出到菜单、
  Leave Charting Mode→退出编辑模式、Skip Time→跳转时间、End Song→直接结束、
  Toggle Practice Mode→练习模式开关、Toggle Botplay→自动演奏开关、BACK→返回；
  难度名（Easy/Normal/Hard）走 `diffName` 一起翻。英文语言下原样返回。
- `regenMenu()`：`new Alphabet(90, 320, Lang.pauseLabel(menuItems[i]), true)`，只改显示。
- 左侧信息：难度名走 `diffName`（英文仍是大写原样）、`Blueballed: N` → `死亡次数：N`。
- 角标：`PRACTICE MODE` → `练习模式`，`CHARTING MODE` → `编辑模式`。
- 载谱失败提示：`ERROR WHILE LOADING CHART:` → `谱面加载失败：`。
- 进入暂停时若为中文：`Alphabet.zhFontAll = true`、`zhBlackText = false`（黑底白字），离开复位。

## 边界
- 只在中文模式生效；`lang = English` 时整块行为跟原来完全一样。
- 菜单项的判定逻辑、跳转时间、切换难度全都没动。

只出源码，不出编译包。
