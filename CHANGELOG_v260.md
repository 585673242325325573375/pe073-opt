# v260

## 录制模式支持音轨（渲染模式不加）

### 背景
录制模式（v208，`LiveRecorder`）是实时 1:1 的：不接管时间轴、音频照常播、掉帧按真实时间补帧。
所以它录出来的视频时间轴 = 歌曲时间轴，音频不需要"采集"，直接用这首歌的 `Inst` / `Voices` 合成即可，天然对齐。
渲染模式（`RenderRecorder`）是变速跑的，时间轴是假的，加声音必然漂移 —— 所以本版**只给录制模式加**。

### 新增开关
- `ClientPrefs.recordAudio`（默认开，"录制带声音"）
- 位置：选项 → 录制模式设置 → 第一项下面
- 语言键：`opt_record_audio` / `opt_record_audio_desc`

### 实现
1. `LiveRecorder.begin(songName)` 记下 `songRef`（歌名）
2. `LiveRecorder.commit()`（玩家按回车保存）时：
   - 开启 `recordAudio` 且有歌名 → 先 `muxAudio()` 合成，成功再改名成正式文件
   - 否则维持原来的 `rename(temp → out)`，无声但绝不丢片
3. `muxAudio()`：
   - 动态探测这首歌有哪些音频文件：`Inst` 必有（没有就放弃合成）；`Voices` / `Voices-Player` / `Voices-Opponent` 有几个收几个
   - 1 路 → `-map 0:v -map 1:a` 直接映射
   - 2~4 路 → `amix=inputs=N:duration=longest` 全混
   - 视频流 `-c:v copy` 直通，不重编码；音频 `aac 192k`
4. `findSongAudio(song, key)`：先走 `Paths.modsSounds('songs', ...)`（mods / 全局 mods），再退到 `assets/songs/...`，返回真实路径，`FileSystem.exists` 判定

### 覆盖的情况
| 歌的情况 | 结果 |
|---|---|
| Inst + Voices | 两路 amix |
| Inst + Voices-Player + Voices-Opponent | 三路 amix |
| 只有 Inst | 单路直接映射，不混音 |
| 连 Inst 都没有 | 跳过合成，输出原样无声视频 |
| ffmpeg 合成失败 | 回退 rename，无声但不丢视频 |

### 已知限制
- 录制期间暂停 / 中途跳时间 → 视频会比音频长（尾部留静音或多出段落），
  要做到逐段对齐需要累加暂停时长再用 atrim 截，本版未做。
- 需要 `ffmpeg.exe` 在游戏根目录（录制本身就已经需要）。
