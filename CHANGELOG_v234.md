# v234 — 主界面加一行 Singularity，启动 intro 改掉 Psych

## 1. 主界面（MainMenuState）左下角加一行
原本两行：
```
Psych Engine v0.7.3
Friday Night Funkin' v0.7.3
```
现在三行，新的在最上面：
```
Singularity Engine v0.0.0
Psych Engine v0.7.3
Friday Night Funkin' v0.7.3
```

- 新行 `Singularity Engine v0.0.0`，写死 0.0.0，跟内部版本号无关；
- 字体、颜色、描边、字号（VCR OSD Mono / 16 / 白 / 黑描边）跟下面两行完全一致；
- 位置 `FlxG.height - 64`，正好在原来那行上方 20px，和下面两行等距；
- **原来那行 `Psych Engine v0.7.3` 一个字没动**，保留作为底座版本。

## 2. 启动 intro（TitleState）的引擎名
进主菜单之前那段滚动字幕，第一句是 `Psych Engine by`，改成 `Singularity Engine by`。
后面 `Shadow Mario` / `Riveren` 这些作者署名没动。

## 实现方式
这两个文件走 `add/states/` 整包覆盖，不动 `patches/`，也不动 workflow —— 所以不会触发构建，只出源码。

只出源码，不出编译包。
