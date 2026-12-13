# v188

## 修复：超级性能模式下角色唱完不回待机
现象：超级性能模式 + 角色动画都打开时，出现单边演唱（只有一方有音符、另一方没唱），
唱完的一方在动作结束后一直停在 sing 姿势，不会回到 idle。
对方开始唱时对方正常切 sing、自己这时才回 idle。

原因：
- `PlayState.update()` 里普通路径是「keysCheck / botLiteHit + playerDance」，
  超级性能模式那条分支为了省性能把整段都空掉了，`playerDance()` 也不再每帧执行。
- 我方回 idle 只剩 `spCharSing()` 里那一次调用，而 `spCharSing()` 只在这一帧有
  音符过线记账、且 `charAnim` 打开时才会走到；一旦这段音符唱完、场上没有过线音符，
  这个调用就停了，于是角色定格在 sing。

改法：
- 超级性能模式分支补上 `playerDance()`：不按键、不打 bot，但待机回落照做。
- `spCharSing()` 里对对手也加一层显式回落：按 `holdTimer` 与
  `stepCrochet * 0.0011 * singDuration` 的同一阈值判定，超时且当前是 sing 就 `dance()`，
  避免时序差导致对手也停在 sing。

修复后的行为：
- 谁在唱谁播 sing；唱完超过 sing 保持时间就回 idle，单边演唱也一样。
- 对方开始唱时，对方切 sing，自己这边回 idle。
- 自己再次唱时，自己切回 sing。

## 打包
- 只出源码，不触发构建。
