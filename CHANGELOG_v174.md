# v174 — 物量统计速度可调（5 万 – 5 亿 / 帧）

## 新增设置

`Options → 优化设置`，紧跟在「显示并计算 NPS」之后：

- **物量统计速度** / `HUD note counting speed`
- 字段：`ClientPrefs.data.hudCountBatch`（Float）
- 范围：**50,000 – 500,000,000**（5 万 – 5 亿颗/帧），默认 50,000
- 操作：左右键以 1 万/次步进，**回车弹出数字输入框**，输完再回车确认，和「同屏物量上限」「跳读预算」完全一致

## 行为

左侧 HUD 统计总物量时，每帧从 `packs` 扫多少颗由这一项决定：

```haxe
var batch:Int = Std.int(ClientPrefs.data.hudCountBatch);
if (batch < 50000) batch = 50000;
else if (batch > 500000000) batch = 500000000;
var end:Int = hudCountPtr + batch;
```

- 默认 5 万：2.5 亿的谱面约 83 秒统计完（原行为，严格向后兼容）
- 50 万：约 8 秒
- 500 万：约 0.8 秒
- 5 亿：一帧扫完，等于瞬间出总数，但会明显卡一下（2.5 亿约 1–2 秒的单帧开销）

## 注意

- 该值只在左侧 HUD 打开时才会用到（`showDetailHud` 关闭时不做统计）。
- V7 分块缓存（`packs == null`）依旧不做分侧统计，直接显示总物量，与此项无关。
- 值域做了二次夹取，即使存档里被改坏也不会越界。

## 改动文件

- `patches/ClientPrefs.hx.patch`
- `patches/PlayState.hx.patch`
- `add/options/OptimizationSettingsSubState.hx`
- `add/backend/Lang.hx`

## 状态

仅源码，未编译。
