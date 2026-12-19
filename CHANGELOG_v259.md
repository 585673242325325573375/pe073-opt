# v259 — 超级性能模式的长条合并（单贴图拉伸）

## 一句话

开启「超级性能模式 + 更好的箭头吞噬」时，一条长条不再拆成 `1 + floor(susLen/格) + 1` 个 Note 对象，
而是固定 **2 个**：一段 `hold` 贴图沿 Y 轴拉满整条 + 一段 `holdend` 收尾。

## 为什么可以这么干

超级性能模式下所有音符都是 `ignoreNote = true`：

- 不参与 miss 判定
- 不触发连击/评分
- 命中与 NPS 统计走 `ChartCache` 的 packs 表（`spScanSettleLanes` / `superPerfTick`）

也就是说这一层的 `Note` **纯粹是视觉对象**。既然不判，就没有「段」的语义需求，合并它不影响成绩。

## 改动

### 1. `source/objects/Note.hx`

新增字段：

```haxe
public var spMergedSus:Int = 1;   // 这条段合并了几格，1 = 没合并
```

`followStrumNote()` 的 downScroll 定位改成按「单格高度」算：

```haxe
var spSegScaleY:Float = scale.y;
if (spMergedSus > 1) spSegScaleY = scale.y / spMergedSus;
y -= (frameHeight * spSegScaleY) - (Note.swagWidth / 2);
```

不这么改的话，`scale.y` 拉满后整条会被往上推出去（因为原式拿 `frameHeight * scale.y` 当位移量）。

### 2. `source/states/PlayState.hx` / `buildCacheNote()`

`floorSus > 0` 时走新分支：

```haxe
var spMergeSus:Bool = ClientPrefs.data.superPerf && ClientPrefs.data.spBetterSwallow && !PlayState.isPixelStage;
if (spMergeSus) {
    // midNote：hold 贴图，scale.y = 单格 × floorSus
    // endNote：holdend，位置 = 头时间 + 格 × floorSus
} else for (susNote in 0...floorSus + 1) { ...原逻辑... }
```

缩放链复刻原版两步：

```haxe
midNote.scale.y *= (Conductor.stepCrochet / 100 * 1.05 * spSpeed);
midNote.scale.y *= Note.SUSTAIN_SIZE / midNote.frameHeight;
midNote.scale.y /= playbackRate;
midNote.scale.y *= floorSus;
```

### 3. 缓慢吞噬 / 按住标记跟着改

两处原来按「一格」算的，遇到合并段要按「整条」算：

```haxe
// spHideAt
if (daNote.spMergedSus > 1) spSegH *= daNote.spMergedSus;
// spHoldEnd
if (daNote.spMergedSus > 1) spSegMs *= daNote.spMergedSus;
```

不改的话长条过线一格就整条消失（合并后 `spStepMs` 只代表一格）。

## 生效条件与回滚

只在这三个条件同时成立时生效：

1. `superPerf` 开
2. `spBetterSwallow`（更好的箭头吞噬）开
3. 非像素舞台（`isPixelStage == false`，像素舞台走原逻辑）

回滚：关掉「更好的箭头吞噬」即可，代码自动走原路径。

## 已知差异

- **贴图会被纵向拉伸**：长条越长纹理越糊，这是 `scale.y` 拉伸的固有代价，TE 用同一套做法。想要清晰纹理需要 UV 重复 shader，不在本版范围。
- **`guitarHeroSustains` 的伤害倍率**：原来按 `tail.length + 1` 算，合并后 tail 只有 2 段，倍率会变小。超级性能模式不判 miss，正常不会触发；若同时开了该玩法选项，建议关掉长条合并。
- **像素舞台未合并**：像素长条尺寸常量多，合并容易错位，先不动。

## 预期收益

| | v258 | v259 |
|---|---|---|
| 10 秒长条对象数 | 约 68 | 2 |
| 同屏 100 条长条 | 数千对象 | 200 对象 |
| 判定 | 不判 | 不判（不变） |

内存和绘制都在长条这一段从 O(长度) 降到 O(1)。
## v259.1

- 主界面左下引擎版本号 `Singularity Engine v0.0.0` → `v0.0.1`（`MainMenuState.hx`）。
