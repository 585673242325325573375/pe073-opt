# v196 — 修复「关掉 hcc 换歌，还在放上一首的谱面」

## 根因

`ChartCache.stubJson / stubFolder` 是给「重开歌曲」用的占位标记：缓存谱进 PlayState 后，SONG 里是没有音符的空壳，靠这两个字段记住是从哪个 json 载入的，重开时再挂一次。

问题在于：**这两个字段只在缓存分支里被赋值，从来没有被清空过。**

于是流程变成这样：

1. 开 hcc 放 A → `stubJson = "A"`；
2. 退出去，把 hcc 关掉，选 B → B 走普通 json 路径，不碰 stub 标记，`stubJson` 还是 `"A"`；
3. 进 PlayState `create()`，条件 `!ChartCache.active && stubJson.length > 0` 成立 → **把 A 又加载了一遍**，B 直接被覆盖。

## 修法

**1. 每次载谱先作废占位标记**
`Song.loadFromJson()` 第一行就把 `stubJson / stubFolder` 清掉，后面哪个分支需要，自己重新赋值。缓存路径、超 8MB 的大谱面路径都会重新设，普通 json 路径则保持清空状态，`create()` 就不会再乱重载。

**2. 重载前多一道「确实没音符」的检查**
新增 `PlayState.isStubSong()`：遍历 SONG 的 section，只有 `sectionNotes` 全空（真正的音符在 ChartCache 表里）才认为是占位谱。这样即使哪天别处又把标记漏清，也不会把完整 json 的歌重载成旧歌。

**3. 清缓存时把元数据一起清**
`ChartCache.clear()` 原来只清音符表和游标，`key / label / metaSong / metaStage` 全留着。现在一并复位（`metaPlayer1/2`、`metaGF` 恢复默认 `bf/dad/gf`，不置空），避免舞台名、角色名串味。

## 运行日志

切换歌曲时可以对照 console：

- `[Song] reload stub xxx` —— 只在真的是占位谱重载时才出现；换歌时不该看到它，看到了说明还有别的地方在泄漏。

## 改动文件
- `patches/Song.hx.patch`
- `patches/PlayState.hx.patch`
- `add/backend/ChartCache.hx`