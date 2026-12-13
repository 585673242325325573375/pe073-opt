# v195 — 修复「开 stageFromJson 还是黑舞台」

## 黑舞台的三个成因，这次一起堵掉

**1. 缓存里的 stage 是空的，开关等于没开**
hcc / 分块缓存里只留了 `metaStage`，有些谱面写缓存时这个字段是空的（或旧缓存根本没写），于是 `SONG.stage` 被兜底成 `'stage'`，`StageData.loadDirectory` 拿到的就是默认舞台，自定义舞台自然不出现。

现在开启 `stageFromJson` 时，如果缓存里的 stage 为空或等于 `'stage'`，会**直接去谱面 json 文本里把 `"stage"` 的值捞出来**：流式读取，每次 1MB，最多扫前 64MB，命中就停，不会把几十 GB 的谱面整个读进内存。捞到之后写回 chart 再走 `loadDirectory`。

**2. stage json 里的 directory 把 mod 资源带沟里**
`StageData.loadDirectory` 会把 `directory` 交给 `Paths.setCurrentLevel()`。一旦它不是 `shared`，`Paths.image()` 就会先去 `week_assets/<dir>/` 找，而 mod 的图片不在那儿，回退到 shared 也找不到 → **舞台所有 sprite 变成 null，画面纯黑**。

现在加了白名单：只有原版关卡目录（stage / spooky / philly / limo / mall / mallEvil / school / schoolEvil / tank / week1~week7）保留，其余一律回退 `''`（即 shared），并打一条 trace。

**3. 重开歌曲时 level 目录没被消费**
`StageData.forceNextDirectory` 是在 `LoadingState` 里消费的，但暂停菜单重开、直接从设置返回这类路径不走 `LoadingState`，目录就一直残留上一次的值，舞台按旧目录找资源 → 黑。

现在 `PlayState.create()` 里补了一次消费：如果发现 `forceNextDirectory` 还没被清掉，就地 `setCurrentLevel` 再清空。

## 附带的兜底与日志

- `curStage` 不在原版 9 个舞台里、又找不到 `stages/<curStage>.lua` / `.hx` 脚本时，自动建一个 Week1 舞台兜底，不再留一片黑让人以为游戏崩了。
- 新增诊断日志，跑一次在 console 里能看到：
  - `[Stage] stage=xxx levelDir=xxx`（最终采用的舞台名与关卡目录）
  - `[Stage] level dir "xxx" 没有对应资源库，回退 shared`
  - `[Stage] late apply level dir: xxx`
  - `[Stage] 找不到 stages/xxx.lua|.hx，用默认舞台兜底`

## 改动文件
- `patches/Song.hx.patch`
- `patches/PlayState.hx.patch`