# v177 — 显示最高内存（右上角 Memory 行）

## 新增设置
`Visuals and UI` → **显示最高内存 / Show Memory Usage**（`showMemoryHud`，bool，**默认关**）。
关闭时和原来完全一样，不创建任何可见元素、不做任何取数。

## 显示效果
开启后屏幕右上角一行：

    Memory:540.14MB/1.14GB

- 斜杠左边 = 当前堆占用
- 斜杠右边 = **本首歌**内的峰值（进歌时归零，换歌重算，方便单独测一张谱吃到多少）
- 小于 1GB 用 MB 显示，超过 1GB 自动切 GB，都是两位小数
- 0.2 秒刷新一次（不是每帧拼字符串），字号 16、VCR 字体、白字黑边、右贴边
- `hideHud` 打开时一起隐藏；**渲染模式下强制隐藏**，不会把内存数字录进视频

## 取数口径
`cpp.vm.Gc.memInfo64(MEM_INFO_CURRENT)`，即「含未回收垃圾的当前占用」。
这个值会随 GC 锯齿跳动，但最接近任务管理器里看到的数字，也正好能看出 GC 有没有在干活。
没有用 `MEM_INFO_USAGE`（上次回收后的净用量），那个会明显偏低。

## 改动位置
- `add/backend/MemoryUtil.hx`：新增 `usedBytes()`、`fmtBytes()`、`fmt2()`（自己实现两位小数，hxcpp 上没有 `Float.toFixed`）
- `patches/ClientPrefs.hx.patch`：新增 `showMemoryHud` 字段
- `patches/VisualsUISubState.hx.patch`：新增该选项
- `patches/PlayState.hx.patch`：创建 `memTxt`、在 `updateNativeHUD()` 尾部更新
- `add/backend/Lang.hx`：中英文词条

## 备注
右对齐没有用 `FlxTextAlign` 常量，而是每帧按 `FlxG.width - memTxt.width - 12` 定位，避免依赖对齐枚举的作用域。
