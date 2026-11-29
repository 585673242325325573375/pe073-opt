Psych073 性能改版 —— 已记录但暂不处理的待办

1) Int32 溢出（用户实测确认）
   - 现象：分数超过 2147483647 后变负。
   - 原因：songScore / score / totalNotesHit / combo / maxcombo / ChartCache.cursor / ChartCache.total
     等都是 Haxe Int（Int32），累计值超上限即回绕。
   - 影响面：
     a. 分数负值（已实测）
     b. 超过约 21.47 亿 note 时，cursor/total 回绕 → 游标错乱、结算清零
   - 若要冲 31 亿 note（圈内传闻的更高记录），必须先把计数器与游标 Int64 化，
     谱面时间单位也要确认（毫秒 Int 在 ~24 天处到顶，暂不阻塞）。
   - 状态：用户要求"先不解决，先记着"。

2) 像素切片 / 折叠（对标 HRK+JS 的 H-Slice、SE 的 turboKeepNote）
   - 目标：同屏按像素间距折叠，只保留代表箭头，group 计数走数据层结算；
     解决"高 NPS 段箭头稀疏 / 只剩一条线"的观感，同时减少对象轮换开销。
   - 状态：待用户确认开工。

3) 箭头 sprite 环形池（不复用 Note，只复用 sprite）
   - 目标：消掉每帧 new Note 的 0.4~2ms 开销 + GC 抖动（含首次进高物量段卡几下）。
   - 状态：待定。

4) 结算预算闭环（对标 SE 的 _bulkAcc / drainBudget）
   - 目标：极端帧不堆积，配 bulkSkip 做限流 + 补偿。
   - 状态：待定。

参考实测数据（用户提供 / 公开可查）：
   - 本改版 #73~#76：2500 万 note → 峰值 1.4 GB；2000 万 → 725 MB；峰值 87771 NPS @ 90 帧
   - SE：1000 万 ≈ 1 GB；3 亿 ≈ 6 GB（约 20 B/颗）
   - HRK + JS Engine（H-Slice）：9.99 亿 note / 峰值 ~2200 万 NPS / 60 帧；20 亿 note ≈ 50 GB（约 25 B/颗）
   - 原版 Psych 0.7.3：1275 万 → 10.07 GB（约 790 B/颗）

5) Android 触摸层（B 方案，暂缓）
   - 决定：先修完 Windows 端 bug 再动，避免两套代码和双倍编译时间。
   - 方案：抽一层「触摸事件 → keyPressed/keyReleased」，Android 用真实触摸，桌面用鼠标左键模拟；
     全部用 #if android / #if desktop_debug 包住，Windows 正式包不受影响。
   - 已确认：0.7.3 桌面仓库没有 source/mobile/，触摸层需自建（不是漏搬）。
   - 待办前置：README_android.md 已在 38457262369361922/PE073_android/ 里。
