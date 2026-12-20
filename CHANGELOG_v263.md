# v263 — 假物量预演（noteMultiplier.json）+ WR 模式

## 一、这一版解决什么

以前假物量（JSE 的 `Change Note Multiplier`）是「B 方案」：开局显示真实物量，播到假物量段才往上加，分母中途跳数。

v263 改成**开局即终值**：加载时把整首按倍率展开一遍，得到假物量总数，直接当分母。分子照常逐颗累加，两者始终同步，不会出现「开头真值、后面才添加」。

## 二、硬约束（全部遵守）

| 约束 | 做法 |
|---|---|
| 必须扫描 | 运行时扫：`times`（音符时间）× `entries`（倍率事件时间）双指针合并，一遍算完 |
| 不介入 `.hcc` | 结果只放内存（`NoteMultiplier.fakeTotal`），一个字节都不写缓存 |
| 不升缓存版本 | `.hcc` 保持 v5 / v6 / v7，不需要 v8，老谱面不用重转 |
| 独立命名 | 引擎固定认 **`noteMultiplier.json`**（功能命名），与 `events.json` 区分；没有这个文件就是真实物量，不做隐式回退 |

## 三、文件放哪

```
mods/<你的mod>/data/<歌曲目录>/noteMultiplier.json
```

也就是和谱面 `song.json` 同一个目录（Psych 的 `Paths.getTextFromFile('data/<歌曲目录>/noteMultiplier.json')` 会自动遍历当前 mod 和全局 mod）。

### 格式（三种都认）

最简单（推荐手写）：

```json
[
  [66782.6086956522, "10101010101010101010101010101010"],
  [100173.913043478, "1"],
  [300521.739130435, "999999999999999999999999999999999999999"],
  [367304.347826087, "1"]
]
```

第一项是毫秒（和 `events` 一样，不是秒），第二项是倍率串。

也可以直接把 JSE 的事件文件改个名拿来用（`{"events": [...]}` 或 `{"song": {"events": [...]}}` 都能解析）。

另外附带了一份 `noteMultiplier.example.json`，内容就是上面那首 JSE 谱面的四条事件，可以直接改名使用。

## 四、WR 模式（新开关，默认关）

位置：**Options → Gameplay Settings → 最后一项（`Sustains as One Note` 上面）**，名字 `WR Mode` / `WR 模式`。

- 打开：忽略 `noteMultiplier.json`（以及任何倍率），物量只算真实颗数；底部状态条前面会加 `[WR]` 标记
- 关闭：走假物量口径（有 `noteMultiplier.json` 时生效）
- 默认关闭 —— 只有申报世界纪录才需要打开

## 五、改动清单

| 文件 | 改动 |
|---|---|
| `add/backend/NoteMultiplier.hx` | **新增**：JSON 解析 + 双指针预演 + 倍率规则 `mulOf()` |
| `patches/PlayState.hx.patch` | `generateSong` 后调用预演（WR 模式跳过）；`createNativeHUD` 里假物量时直接赋 `fakePlayer/fakeOpp`（不再逐颗扫）；`chartNotesLoaded` / `chartNoteCount` 给 Lua 的值改为假物量总数；底部状态条加 `[WR]` 标记 |
| `patches/ClientPrefs.hx.patch` + `add/backend/ClientPrefs.hx` | 新增 `wrMode:Bool = false` |
| `patches/GameplaySettingsSubState.hx.patch` | 新增 `WR Mode` 开关 |
| `add/backend/Lang.hx` | `WR Mode` 中文翻译 |

## 六、算法细节

```
i = 0（音符）; ei = 0（事件）
seq = ""; idx = 0
while i < ChartCache.total:
    当 entries[ei].t <= times[i]:  seq = entries[ei].seq; idx = 0; ei++
    m = seq 为空 ? 1 : mulOf(seq[idx]); idx = (idx+1) % len
    fakeTotal += m
    mustSide ? fakePlayer += m : fakeOpp += m
    i++
```

- 切换事件时索引归零（事件是「从这一段开始重新轮换」）
- 最后一个事件之后的音符继续按最后一段串轮换（倍率是持续状态）
- 1 亿颗的扫一遍大约 0.5～1.5 秒，放在加载阶段

## 七、待核实 / 已知限制

1. **倍率规则未定**：JSE 仓库已经 404，拿不到源码。目前规则是「该位数字 = 倍率，`0` 按 1 倍处理（不吞物量），`9` 封顶」，全部集中在 `NoteMultiplier.mulOf()` 一个函数里 —— 拿到 JSE 的 `PlayState.hx` 后只改这一处。
2. **v7 分块谱面不支持**：分块时 `ChartCache.packs == null`，没有整表就没法逐颗对位，自动回落到真实值（HUD 走原来的各半估算）。
3. **Hits 分子仍是真实命中**：分母放大、分子按实际击中累加，所以百分比会偏低。如果以后要「命中一颗算 9 颗」，改 `v252Hits/songHits` 的累加处（这版没动，避免影响判定和结算）。
4. `.hcc` 里本来就带了 `events`，回退代码 `parseEvents()` 保留在文件里但**默认注释掉**，想启用把那一行打开即可。