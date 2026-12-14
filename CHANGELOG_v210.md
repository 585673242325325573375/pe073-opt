# v210 — 开 hcc 时重进/返回后回落 json 的修复

## 现象
开启 hcc 后，下面三种操作退回来时会按 **json** 加载谱面（内存里重新建完整树），而不是读 hcc：

1. 暂停界面 → 重置谱面；
2. 暂停界面 → 进设置 → 退回；
3. 进谱面编辑器 → 退回。

## 原因（两条，分别命中不同路径）
1. **缓存读取失败后没有重试**。上面这些操作都会让上一个 PlayState 中途销毁，`ChartCache` 里会留下半截静态状态（chunked、winBlock、ckReady、meta* 等）。下一次 `boot()` 读到这些脏状态会直接判成坏文件返回 null，`Song.loadFromJson` 于是继续往下走 json 解析。
2. **编辑器带回来的完整谱一直不换回 hcc**。编辑器为了拿到完整 `sectionNotes` 会把 `SONG` 换成完整 json 谱；退出回 PlayState 时，重挂缓存的判断是「`SONG` 是空的占位谱才重挂」，完整谱不满足，于是这份 json 谱会一直用下去。

## 修法
- `Song.loadFromJson`：`boot()` 返回 null **且缓存文件确实存在**时，先 `ChartCache.clear()` 清干净再读一次；仍失败才回落 json。不清的话这一首之后整局都会按 json 跑。
- `PlayState.create`：重挂缓存的判断加上「开了 hcc 就重挂」，不再只认空占位谱 —— 编辑器回来的完整谱会被 hcc 表替换掉。缓存不可用时 `Song.loadFromJson` 自己会回落，不会更差。

## 范围
只改 `Song.hx` 与 `PlayState.hx` 两个补丁，其他版本功能不动。只出源码，不出编译包。
