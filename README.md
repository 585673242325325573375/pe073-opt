# Psych 0.7.3 优化版 —— 云端编译仓库

这个仓库里**只有补丁和工作流**（不到 20KB），编译时由 GitHub runner 自己去拉 0.7.3 源码、打补丁、编译。

## 怎么用（3 分钟）

1. 手机上打开 https://github.com/new ，仓库名随便（例如 `pe073-opt`），选 **Public**（Public 的 Actions 完全免费、不限分钟），不要勾 README。
2. 建好后点 **Add file → Upload files**，把本包的全部内容拖进去（`.github`、`patches`、`add`、`README.md`），提交。
   - 如果手机上传 `.github` 隐藏目录不方便，用 **Add file → Create new file**，文件名填 `.github/workflows/build-windows.yml`，把 workflow 内容粘进去即可；其余 `patches/`、`add/` 同样可以逐个新建文件粘贴（都很短）。
3. 进 **Actions** 标签 → 左侧 `build-windows-patched` → **Run workflow** → 绿色按钮。
4. 等 15–25 分钟（会装 Haxe、haxelib 全部依赖、编译 Windows 版）。
5. 运行结束后在页面底部 **Artifacts** 下载 `Psych073-Optimized-windows`。
6. 解压，把 `bin/` 里的可执行文件和 assets 一起放进游戏目录即可。

## 编出来包含什么

- Psych Engine 0.7.3 原版功能（不含 Lua 裁剪，保持原样）
- 优化补丁四项：
  1. `禁用垃圾回收`（Options → Optimizations，进歌时关、退出恢复，FPS 显示 `[No GC]`）
  2. `重叠音符隐藏`（0–50px，默认 0 关闭）
  3. botplay 命中不算判定偏差（跳过 popUpScore，不飘字不 splash）
  4. botplay 不播角色唱歌动画
- 设置页中英双语，默认中文

## 为什么不用上传整个 368MB 源码

runner 直接 `git clone` 官方 tag 0.7.3（网络在同一侧，快且稳），再 `git apply` 本仓库里的 4 个补丁 + 复制 3 个新文件。所以你只需要传几十 KB。

## 如果补丁打不上

`git apply` 报了 `patch failed`，说明上游 0.7.3 的 tag 文件有差异。把报错日志贴出来，我按行号重做补丁。
