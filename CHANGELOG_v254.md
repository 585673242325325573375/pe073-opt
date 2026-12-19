# v254 — 窗口标题栏引擎名改为 Singularity Engine (HCC Engine)

## 需求
- Windows 窗口标题栏（任务栏/标题条）里原来的 `Friday Night Funkin': Psych Engine` 换成自己的引擎名，
  并在后面追加 `(HCC Engine)`；不带版本号。

## 现状确认
- Psych 0.7.3 里没有任何运行时设置窗口标题的代码（`source/` 下只有 `Main.hx` 的 `stage.window.setIcon`），
  标题完全来自 `Project.xml` 的 `<app title="...">`（lime 默认拿它当窗口标题 + 任务栏名）。

## 实现
- 新增 `patches/Project.xml.patch`：
  `<app title="Friday Night Funkin': Psych Engine"` → `<app title="Singularity Engine (HCC Engine)"`
- 构建流程 `.github/workflows/build-windows.yml` 在补丁段末尾增加
  `git apply --whitespace=nowarn ..\patches\Project.xml.patch`（否则构建不会带上这个改动）。
- 保持不动：主菜单左下角 `Singularity Engine v0.0.0`、闪屏 `Singularity Engine by`、菜单顶部原版 `Psych Engine v0.7.3`。
- 未改 `file="PsychEngine"`（exe 文件名）、packageName、version，避免影响存档目录与更新检测。

## 变更文件
- `patches/Project.xml.patch`（新增）
- `.github/workflows/build-windows.yml`
