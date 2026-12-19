# v255 — 窗口标题前面补回「Friday Night Funkin': 」

## 需求
- 在 v254 的 `Singularity Engine (HCC Engine)` 前面补上原版前缀 `Friday Night Funkin': `。

## 结果
- 窗口标题栏 / 任务栏显示：`Friday Night Funkin': Singularity Engine (HCC Engine)`
- 只改 `patches/Project.xml.patch` 一行，其余（主菜单左下角、闪屏、菜单顶部原版字样、exe 文件名）全部不动。

## 变更文件
- `patches/Project.xml.patch`
