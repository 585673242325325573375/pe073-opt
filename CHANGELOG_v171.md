# v171 — Freeplay 文案跟随语言设置

## 修的问题

切到 English 之后，Freeplay（选歌界面）里这两处仍然是中文：

- 底部提示「按 空格 试听歌曲 / 按 Ctrl 打开玩法菜单 / 按 R 重置分数与准确率。」
- 右侧成绩行前缀「最佳成绩: 」

## 原因

这两处不是引擎里的字符串，而是构建脚本 `build-windows.yml` 在编译前用 PowerShell **硬替换**成中文的：

```powershell
$c=$c.Replace('"Press SPACE to listen to ..."', '"按 空格 试听歌曲 ..."')
$c=$c.Replace("'PERSONAL BEST: '", "'最佳成绩: '")
```

替换发生在编译期，等于把中文写死进了代码，运行时再切语言也改不回来。

## 修法

- 新增 `patches/FreeplayState.hx.patch`，把两处字面量改成查表：

```haxe
var leText:String = backend.Lang.tr("Press SPACE to listen to the Song / ...");
scoreText.text = backend.Lang.tr('PERSONAL BEST: ') + lerpScore + ...;
```

- 从构建脚本里删掉那两行硬替换（保留 `Lang.diffName` 的难度名替换，那部分本来就是双语）。
- `add/backend/Lang.hx`：把空格提示的中文措辞统一为「按 空格 试听歌曲 / 按 Ctrl 打开玩法菜单 / 按 Reset 重置分数与准确率。」，「PERSONAL BEST: 」保持「最佳成绩: 」。

## 效果

- 中文：与 v170 完全一致。
- English：显示 `PERSONAL BEST: ` 与原文 `Press SPACE to listen to the Song / ...`，不再出现中文。
- 切换语言无需重启，返回选歌界面即生效（字符串在 `create()` 里取，重新进状态就重建）。

## 备注

目前构建期注入中文的地方只剩这两处，已全部清掉；引擎内其它文案都走 `Lang.tr / Lang.t / Lang.hud`。