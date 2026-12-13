# v198 — 打击反馈统一按 105 BPM

## 改了什么

以前评级艺术字、连击数字、箭头按下特效、喷溅这四样东西的节奏都跟着当前谱面的 BPM 走：BPM 160 的谱弹得急，BPM 90 的谱拖沓。现在全部固定按 **105 BPM** 计算，谱面多少 BPM 都不影响。

新增常量（`PlayState`）：

| 常量 | 值 | 含义 |
|---|---|---|
| `ART_BPM` | 105 | 基准 BPM |
| `ART_CROCHET` | 571.43 ms | 一拍 |
| `ART_STEP` | 142.86 ms | 十六分 |
| `ART_CONFIRM_SEC` | 0.17857 s | 箭头 confirm 时长（十六分 × 1.25） |

## 替换点

**1. 评级艺术字 / 连击数字**

`popUpScore()` 里三处 `startDelay: Conductor.crochet * 0.00x` 改成 `ART_CROCHET * 0.00x`，也就是文字停留多久再淡出固定按 105 BPM 的一拍算。淡出本身（0.2 秒）和上抛初速、重力这些物理量本来就是固定的，没动。

弹图间隔 `SP_ART_INTERVAL` 从 16.667 ms（60 次/秒）改成 142.86 ms（105 BPM 的十六分），连续弹的最小间隔跟着节拍走。

**2. 箭头按下特效**

`Conductor.stepCrochet * 1.25 / 1000 / playbackRate` 全部换成 `ART_CONFIRM_SEC / playbackRate`，涉及四处：超性能模式的 `resetAnim`、普通命中的 `strumPlayAnim`、长条按住的 `holdTime`、对手侧命中的 `resetAnim`。

超性能模式的兜底回收时长 `SP_FX_HOLD` 原来写死 0.18 秒，正好和 105 BPM 的 confirm 时长几乎一样，现在直接引用 `ART_CONFIRM_SEC`，语义统一。

**3. 喷溅**

`spawnNoteSplash()` 里新增：按当前皮肤的实际帧数反推帧率，让整段动画固定在一个八分音符（285.7 ms）内播完。不同皮肤帧数不一样，所以不写死 fps，避免有的皮肤播一半就断、有的播完还挂着。

## 没动的部分

- 倒计时定位 `songPosition = -crochet * 5`、倒计时 ticker 间隔：这是音频同步，改了会让谱面和音乐错位。
- 给 Lua 暴露的 `crochet` 值：脚本 API，保持原样。
- 判定窗口、NPS 统计、镜头缩放全部不变。

## 效果

105 BPM 的谱面看起来和以前完全一致；换成别的 BPM，这四样东西的弹起手感也稳定在 105 BPM 的节拍上。

## 改动文件
- `patches/PlayState.hx.patch`