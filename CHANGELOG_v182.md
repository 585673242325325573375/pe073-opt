# v182 — 修编译错误：FlxG.elapsed 是只读的

## 报错
```
source/states/PlayState.hx:2877: characters 9-16 : This expression cannot be accessed for writing
```
字符 9-16 就是 `FlxG.elapsed`。Flixel 5.6.1 里它是 `public static var elapsed(default, null)`，
外部只能读，不能赋值。

## 改法
不再直接写 `FlxG.elapsed`，改用 `FlxG.timeScale` 间接控制：

```haxe
elapsed = RenderRecorder.step();
if (FlxG.elapsed > 0.000001)
    FlxG.timeScale *= (elapsed / FlxG.elapsed);
```

依据是 `FlxGame.hx` 里：
```haxe
FlxG.elapsed = FlxG.timeScale * (_elapsedMS / 1000);   // 可变步长
FlxG.elapsed = FlxG.timeScale * _stepSeconds;          // 固定步长
```
elapsed 与 timeScale 严格成正比，所以按 `目标 / 当前` 修一次就能一帧内精确收敛，
第二帧比例变成 1，不会再漂。

## 配套
- `RenderRecorder.begin()` 记下进入渲染前的 `FlxG.timeScale`
- `RenderRecorder.end()` 恢复它，避免渲染结束后整个游戏跑在异常时间缩放下

## 为什么必须走 timeScale
FlxTween、FlxTimer、`FlxG.sound.update`、plugins 全都吃 `FlxG.elapsed`。
只改 `PlayState.update(elapsed)` 的形参，谱面时间是对的，但判定弹图、镜头补间、血条动画这些
会按真实帧时间走，渲染出来和歌曲对不上。走 timeScale 才能让它们一起按 1/fps 走。
