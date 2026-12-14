# v211 — 修复 v210 引入的「重启歌曲后没有谱面」

## 现象
v210 编译包里，进任意谱面再点「重启歌曲」，重启后**没有任何音符**，只有音乐和倒计时。

## 原因（v210 自己挖的坑）
v210 为了修「编辑器退出后还在用 json」，把 `PlayState.create` 里重挂缓存的条件从「SONG 是空占位谱」放宽成了「开了 hcc 就重挂」。结果：

- 重启歌曲时，手上那份 SONG 是**有音符的**；
- 放宽后照样去 `ChartCache.boot()`，而缓存表如果恰好是空的（`total == 0`），`boot` 会返回一句「空 stub」；
- 这份空 stub 把有音符的 SONG 覆盖掉，`ChartCache.active` 又是 false（`active = total > 0`）；
- 于是 `ChartCache` 不提供音符、`SONG.notes` 也是空 —— 只剩音乐和倒计时。

## 修法
1. **回退** `PlayState.create` 的重挂条件，恢复成只认「空占位谱」才重挂。有音符的 SONG 一律不碰。
2. 在 `Song.loadFromJson` 里补一道空表保护：`boot()` 返回非 null 但 `ChartCache.active == false`（即总音符数 0），直接当坏缓存丢掉并回落 json，绝不让空表顶替谱面。
3. 保留 v210 的「读缓存失败时清一次再重读」（`cachedChart == null` 且文件存在才重试），这条是安全的。

## 副作用说明
编辑器退出后仍然可能继续用 json 谱（旧行为），但不会再出现空谱。要彻底切回 hcc，等后续在 `openChartEditor` 退出时把 SONG 恢复成占位谱再做。

只出源码，不出编译包。
