package backend;

/**
 * 极简双语（中文 / English），只服务本优化包的设置项。
 * 默认中文，设置里把 ClientPrefs.data.lang 改成 'English' 即切换。
 */
class Lang
{
	public static var MAP:Map<String, String> = [
		"vcr" => "vcrcn_option",
		"Note Colors" => "Note颜色",
		"Note Colors (0.7.3)" => "Note颜色 (0.7.3)",
		"Controls" => "控制设置",
		"Adjust Delay and Combo" => "调整延迟与连击",
		"Graphics" => "图像设置",
		"Visuals and UI" => "视觉效果与界面",
		"Gameplay" => "游玩设置",
		"Optimizations" => "优化设置",
		"Invisible Hitbox" => "隐形判定区",
		"If checked, the hitbox will become invisible." => "勾选后，判定区将变为不可见。",
		"Invisible Pause Button" => "隐形暂停键",
		"If checked, the pause button will become invisible." => "勾选后，暂停键将变为不可见。",
		"Extra Setting" => "额外设置",
		"Backup & Restore" => "备份与恢复",
		"Hitsound" => "击打音效",
		"None" => "无",
		"Select which sound plays when you hit a note.
The list comes from data/hitsoundList.txt, so you can add your own
by appending a name to that txt and putting the sound file in sounds/hitsounds/." => "选择击中音符时播放的音效。
列表来自 data/hitsoundList.txt, 你可以往这个 txt 里添加名字,
然后把音频文件放到 sounds/hitsounds/ 里即可自定义音效。",
		"Marvelous Ratings" => "Marvelous 评级",
		"If checked, a 'Marvelous' rating is added before Sick." => "勾选后会在 Sick 之前增加一档 Marvelous 评级。",
		"Judgement Preset" => "判定预设",
		"Custom" => "自定义",
		"Apply a preset judgement timing (Leather Engine / Psych Engine / Friday Night Funkin').
Manually changing any window below will switch this to Custom." => "应用预设判定区间 (Leather Engine / Psych Engine / Friday Night Funkin')。
手动修改下方任意窗口后会自动变为自定义。",
		"Marvelous! Hit Window" => "Marvelous 判定窗口",
		"Changes the amount of time you have
for hitting a \"Marvelous\" in milliseconds.
(Manually editing sets Judgement Preset to Custom)" => "修改“Marvelous”判定所需的时间 (毫秒)。
(手动修改会将判定预设变为自定义)",
		"osu! Tail Judgement" => "osu! 尾判",
		"Judge Hold Note releases by tail timing (osu!mania style). Affects replays." => "长条松键按尾端时机判定（osu!mania 风格）。影响回放成绩。",
		"Tail Judgement Window" => "尾判窗口倍率",
		"Tail judgement window = normal judgement window × this multiplier.
Higher = more forgiving hold releases. (0.5x - 5x)" => "尾判窗口 = 普通判定窗口 × 该倍率。
越大松键越宽容 (0.5x - 5x)。",
		"Select the game display language." => "选择游戏显示语言.",
		"Change the font of lua (if lua is not set)." => "改变lua的字体(如果lua没有设置).",
		"If unchecked, the flickering effect will be canceled after the Bot hits." => "如果未选中将会取消Bot击中后的闪烁效果.",
		"If unchecked, values such as Sick, Good on the left side of the game will not be displayed." => "如果未选中将会不显示游戏左侧的sick,Good等之类的数值",
		"If checked, the note will have a motion blur effect." => "如果选中箭头将会有动 模糊效果",
		"If checked, the color of scoreTxt will change to the color of your opponent's healthBar." => "如果选中,scoreTxt的颜色将会变成对手healthBar的颜色",
		"If checked, the old mods menu will be used instead of the new one." => "如果选中,将使用旧的模组菜单而不是新的模组菜单",
		"If unchecked, hitting \"Sick!\" notes won't show particles." => "如果未选中,则按 \"Sick!\" 音符将不会显示粒子.",
		"Select the Note texture. (0.7.3+ only)
The list comes from images/noteSkins/list.txt, so mods can add their own skins.
Only shown when the engine compatibility mode is 0.7.3 or 1.0.4." => "选择 Note 的材质/皮肤 (仅 0.7.3 及以上)。
列表来自 images/noteSkins/list.txt, 模组可以自行添加皮肤。
仅在引擎兼容模式为 0.7.3 或 1.0.4 时显示。",
		"Choose which base Note material to use.
Old: classic 0.6.3 NOTE_assets.
New: 0.7.3 noteSkins/NOTE_assets.
Independent of the engine compatibility mode." => "选择 Note 的基础材质。
旧版: 经典 0.6.3 NOTE_assets。
新版: 0.7.3 noteSkins/NOTE_assets。
独立于引擎兼容模式。",
		"Controls the RGB coloring shader used by white-based Note textures (0.7.3+ noteSkins).
Follow Chart: the chart's \"No Note RGB\" setting decides (default).
On: always color Notes with the shader.
Off: never color Notes, they keep the raw texture colors." => "控制新版 Note 材质 (0.7.3+ 白底 noteSkins) 所用的 RGB 染色着色器。
跟随谱面: 由谱面的\"关闭 Note RGB\"选项决定 (默认)。
开启: 始终用着色器为 Note 染色。
关闭: 始终不染色, Note 保持材质原本的颜色。",
		"Select the Note Splash texture.
The list comes from images/noteSplashes/list.txt, so mods can add their own splashes.
Works in every engine compatibility mode." => "选择 Note 溅射的材质/皮肤。
列表来自 images/noteSplashes/list.txt, 模组可以自行添加溅射。
在所有兼容模式下都生效。",
		"If checked, hides most HUD elements." => "如果选中,则隐藏大多数 HUD 元素.",
		"What should the Time Bar display?" => "时间栏应该显示什么?",
		"Uncheck this if you're sensitive to flashing lights!" => "如果您对闪光灯敏感,请取消此选项!",
		"If unchecked, the camera won't zoom in on a beat hit." => "如果不勾选,摄像头将不会在打箭头时放大.",
		"If unchecked, disables the Score text zooming every time you hit a note." => "如果不勾选,将禁用每次击打音符时的得分文本缩放.",
		"How much transparent should the health bar and icons be." => "健康条和图标应该有多透明?",
		"If checked, the current FP count will be shown in the score text, can be toggled in-game with F7" => "如果选中,分数文本中会显示当前FP值,游戏中可用F7切换.",
		"If enabled, new FP algorithm will be shown in the Counter" => "如果启用,计数器中会显示新的FP算法结果.",
		"If unchecked, hides FPS Counter." => "如果不选中,将隐藏FPS计数器.",
		"What song do you prefer for the Pause Screen?" => "您更喜欢哪个歌曲用于暂停屏幕?",
		"Streaming Audio" => "流式音频",
		"Decode Ogg Vorbis and MP3 music while it plays instead of decoding the whole track up front.
Saves a lot of memory (a 2 MB song no longer keeps ~20 MB of PCM resident); sound, timing and seeking are unchanged.
Applies the next time a song or menu track is loaded. WAV / M4A always use the full decode." => "边播放边解码 Ogg Vorbis / MP3，而不是进游戏前把整首解码进内存。
能省下大量内存（例如 2 MB 的歌曲不再常驻约 20 MB 的 PCM），音质、判定和拖动进度都不变。
下次加载歌曲或菜单音乐时生效；WAV / M4A 始终整段解码。",
		"On Release builds, turn this on to check for updates when you start the game." => "在正式版中,打开这个选项可以在你启动游戏时检查更新.",
		"Also check for prerelease or preview versions when looking for updates." => "检查更新时也包含预发布/预览版本.",
		"If unchecked, Ratings and Combo won't stack, saving on System Memory and making them easier to read." => "如果不勾选,评分和连击不会叠加,这样可以节省系统内存,而且更容易阅读.",
		"If checked, disables some background details, decreases loading times and improves performance." => "如果选中,则禁用一些背景细节,减少加载时间并提高性能.",
		"If unchecked, disables anti-aliasing, increases performance at the cost of sharper visuals." => "如果不勾选,就会禁用抗锯齿,虽然性能会提高,但画面会显得不那么清晰.",
		"Renderer" => "渲染器",
		"Which graphics API the engine draws the game with.
OpenGL is the default and works everywhere; Vulkan is experimental and currently offered on Windows only.
Switching asks first and takes effect on the next launch. If Vulkan cannot start, the engine goes back to OpenGL by itself." => "引擎绘制画面所使用的图形接口。
OpenGL 是默认选项，所有平台都能用；Vulkan 仍处于实验阶段，目前只在 Windows 上开放。
切换前会先询问，并在下次启动时生效；如果 Vulkan 无法启动，引擎会自动回到 OpenGL。",
		"Press Left / Right to look, ACCEPT to switch (it asks first)" => "按 左 / 右 键浏览，按 确认 键切换（会先询问）",
		"This session is drawing through OpenGL. Vulkan is experimental: switching asks first and falls back on its own." => "本局通过 OpenGL 绘制画面。Vulkan 仍是实验性的：切换会先询问，失败会自动回退。",
		"This session is drawing through Vulkan." => "本局正在通过 Vulkan 绘制画面。",
		"Vulkan is saved and is tried on the next launch. If it cannot start, the engine goes back to OpenGL by itself." => "已保存 Vulkan，下次启动时会尝试。如果启动失败，引擎会自动回到 OpenGL。",
		"Vulkan is drawing this session. OpenGL is the saved choice and takes over on the next launch." => "本局正在通过 Vulkan 绘制画面。已保存的选择是 OpenGL，下次启动时生效。",
		"The last Vulkan launch did not work out, so this session is on OpenGL. Reason: %s" => "上次用 Vulkan 启动没有成功，本局使用 OpenGL。原因：%s",
		"The last launch stopped while Vulkan was starting, so OpenGL is back and the saved choice was reset to it." => "上次启动在 Vulkan 启动过程中中断了，本局已回到 OpenGL，存档里的选择也改回了 OpenGL。",
		"This build has no Vulkan backend, so OpenGL is the only renderer here." => "这个构建没有 Vulkan 后端，只能用 OpenGL。",
		"That renderer is not available in this build." => "这个构建无法使用该渲染器。",
		"Switch the renderer?" => "要切换渲染器吗？",
		"The renderer is chosen while the game starts, so the switch takes effect on the next launch.
If Vulkan cannot start on this device, the engine writes OpenGL back into your settings by itself - a broken driver can never leave you on a black window." => "渲染器是在游戏启动时选择的，所以切换会在下次启动时生效。
如果这台设备无法启动 Vulkan，引擎会自动把 OpenGL 写回设置——驱动有问题也不会让你卡在黑屏上。",
		"Switch" => "切换",
		"Cancel" => "取消",
		"Vulkan could not take over this game, so it keeps running on OpenGL. The saved renderer is back on OpenGL." => "Vulkan 无法接管这次游戏，本局继续使用 OpenGL，存档里的渲染器也已改回 OpenGL。",
		"Vulkan stopped while the game was running. OpenGL cannot take this window back, so the picture stays frozen - restart the game to keep playing on OpenGL." => "游戏运行时 Vulkan 停止了。OpenGL 无法重新接管这个窗口，画面会停留在最后一帧——请重启游戏，用 OpenGL 继续游玩。",
		"Vulkan stopped while the game was running. OpenGL is drawing again, so you can keep playing; restart the game to try Vulkan once more." => "游戏运行时 Vulkan 停止了。OpenGL 已经重新接管画面，可以继续游玩；想再试一次 Vulkan 请重启游戏。",
		"Vulkan could not take over this game. Offering it the window meant releasing OpenGL first, so the game has to be restarted - the saved renderer is already back on OpenGL and the next launch is a plain OpenGL session." => "Vulkan 无法接管这次游戏。为了把窗口交给 Vulkan，本局的 OpenGL 已经先释放了，所以需要重新打开游戏——存档里的渲染器已改回 OpenGL，下次启动就是普通的 OpenGL 会话。",
		"Vulkan stopped while the game was running. OpenGL was released when the window was handed over, so the game has to be restarted - the next launch is a plain OpenGL session unless Vulkan is requested again." => "游戏运行时 Vulkan 停止了。交出窗口时 OpenGL 已经释放，所以需要重新打开游戏——除非再次要求 Vulkan，下次启动就是普通的 OpenGL 会话。",
		"If unchecked, disables shaders. It's used for some visual effects, and also CPU intensive for weaker PCs." => "如果不勾选,会禁用着色器.这是用来实现一些视觉效果的,对于较弱的电脑来说还挺消耗CPU的.",
		"How many times per second the game logic updates (physics, animations, input)." => "每秒游戏逻辑更新次数（物理、动画、输入处理）。",
		"How many frames per second the game renders at.
Can be higher than Update Framerate for smooth visuals on high-refresh monitors.
Works best when Separate Update/Draw is enabled." => "每秒游戏渲染的帧数。
在高刷新率屏幕上可高于更新帧率以获得更流畅的画面。
启用「渲染与更新分离」效果最佳。",
		"If checked, allows the GPU to be used for caching textures, decreasing RAM usage.
Don't turn this on if you have a shitty Graphics Card." => "如果选中,则允许 GPU 用于缓存纹理,从而减少 RAM 使用量.
如果你有一个糟糕的显卡,请不要打开它.",
		"If checked, preloads script images before gameplay with a loading screen.
Reduces lag during songs at the cost of initial load time." => "如果勾选，会在游玩前用加载界面预加载脚本所需图片。
减少歌曲中的卡顿，代价是首次加载时间增加。",
		"Choose your window mode (Press ACCEPT to apply changes).
Borderless is a true borderless window that covers the screen without switching the display mode, so it avoids the black flash / Auto HDR switch real fullscreen can cause.
Press F11 at any time to switch between windowed and borderless." => "选择你的窗口模式(按 ACCEPT 鍵应用更改).
「无边框」是真正的无边框窗口全屏：铺满屏幕但不切换显示模式，所以不会像真全屏那样触发黑屏 / Windows 自动 HDR 切换。
游戏中按 F11 可随时在「窗口化」与「无边框」之间切换。",
		"Play an animation before the window closes when you press Alt+F4 or click X.
Off: close instantly.
Squeeze: squish the window height first, then the width.
Zoom: shrink everything toward the center.
Drop: shrink while falling down.
Slide: shrink while sliding to the left." => "按 Alt+F4 或点击关闭按钮时，在窗口关闭前播放的动画。
关闭：立即退出。
压扁：先压扁高度，再压扁宽度。
缩放：向中心缩小。
坠落：一边缩小一边下落。
滑出：一边缩小一边向左滑出。",
		"How fast the close animation plays. 1.0x is the default speed; higher values play faster." => "关闭动画的播放速度。1.0 为默认速度，数值越大播放越快。",
		"Check this if you want to play with a controller instead of using your Keyboard." => "如果你想用手柄玩而不是用键盘,可以看看这个.",
		"Choose which Psych Engine version's mod API/UI to emulate.
Auto keeps the previous behavior (0.6.3, or 0.7.3 if the old compatibility toggle was on).
Note-related callbacks (onSpawnNote, goodNoteHit, note splash...) adapt automatically." => "选择要模拟的 Psych Engine 版本, 以兼容对应版本的模组 API 与界面。
Auto 沿用旧行为 (默认 0.6.3; 若旧的 0.7.3 兼容开关开启则模拟 0.7.3)。
Note 相关回调 (onSpawnNote、goodNoteHit、溅射等) 会自动适配。",
		"If checked, lua will use the Psych Engine 0.7.3 method to be compatible with Psych Engine 0.7.3 mods." => "如果选中,lua将使用Psych Engine 0.7.3的方法来兼容Psych Engine 0.7.3的模组.",
		"If checked, shows keyboard feedback." => "如果勾选的话,就会显示键盘反馈",
		"If checked, notes go Down instead of Up, simple enough." => "如果勾选的话,箭头就会向下而不是向上,挺简单的.",
		"If checked, your notes get centered." => "如果勾选的话,你的箭头会居中.",
		"If unchecked, opponent notes get hidden." => "如果不勾选,对手的箭头会被隐藏.",
		"If checked, you won't get misses from pressing keys while there are no notes able to be hit." => "如果勾上这个,你在没有可打音符的时候按键就不会算失误了.",
		"If checked, pressing Reset won't do anything." => "如果选中,按重置就没什么作用了.",
		"If checked, the HP bar and icon movements will become smoother.
For some levels, there may be unspeakable bugs and performance penalty." => "如果选中,HP bar和icon运动会变得更加流畅
对于某些关卡可能会出现不可言喻的bug和性能损失",
		"Changes the opacity of the note underlay." => "note黑色轨道透明度",
		"Funny notes do \"Tick!\" when you hit them." => "击打箭头时会发出 \"滴!\" 的声音.",
		"Changes how late/early you have to hit for a \"Sick!\".
Higher values mean you have to hit later." => "这改变了你需要多晚/多早才能打出一个 \"Sick!\".数值越高,说明你需要打得越晚.",
		"Changes the amount of time you have for hitting a \"Sick!\" in milliseconds." => "改变你在毫秒内击中\"sick\"的时间(判定区间)",
		"Changes the amount of time you have for hitting a \"Good\" in milliseconds." => "改变你在毫秒内击中\"good\"的时间(判定区间)",
		"Changes the amount of time you have for hitting a \"Bad\" in milliseconds." => "改变你在毫秒内击中\"bad\"的时间(判定区间)",
		"Press C to customize your android controls." => "按 C 自定义您的 Android 控件.",
		"Changes how many frames you have for hitting a note earlier or late." => "改变你按音符时提前或者晚点的容错帧数.",
		"Async Judgement" => "异步判定",
		"Judges each press by the moment it actually went down, not by the frame that noticed it.
Removes up to one frame of timing error, so your hit ms stops moving with the frame rate.
Applies to the keyboard and to the touch controls (hitbox and virtual pad); gamepad and mouse clicks keep their own timing.
Replays record the press times and judge by them again.
Turning this on makes judged ms about 8ms earlier on average (the old path always ran half a frame late)." => "按键用它自己按下的那一刻判定，而不是被检测到的那一帧。
消掉最多一整帧的判定误差，打击 ms 不再随帧率跳动。
键盘和触屏都生效（Hitbox 和虚拟按键）；手柄和鼠标点击保持原有判定方式。
回放会记录并复用按键时刻。
开启后判定值平均前移约 8ms（旧路径一直偏晚半个逻辑步）。",
		"If checked, Hold Notes can't be pressed if you miss, and count as a single Hit/Miss.
Uncheck this if you prefer the old Input System." => "如果选中, 长条将被视为一个音符,如果你miss了长条,就会被计为一个miss,并且无法再继续按住长条.",
		"If checked, the game will record your inputs and save them with your score.
This allows you to watch replays later." => "如果选中, 游戏会记录你的输入并将其与你的得分一起保存.
这允许你在稍后查看回放.",
		"Last Note Animation" => "末键动画模式",
		"If checked, character animation will only use the last pressed note's direction when multiple notes are hit simultaneously, reducing visual twitching." => "如果选中，同时按下多个Note时角色动画只按最后一个按到的Note的方向播放，减少因动画切换产生的视觉抽搐。",
		"If checked, Hscript will handle errors the same way as LUA, which may have some impact on Hscript." => "如果选中, Hscript 将以与 LUA 相同的方式处理错误,这可能会对 Hscript 产生一些影响.",
		"Ignore Error-Loop Scripts" => "忽略循环报错脚本",
		"If a Lua/HScript keeps throwing errors every frame, ignore that script once it reaches the error limit instead of spamming errors non-stop." => "如果某个 Lua/HScript 每帧都反复报错，当它达到报错上限后就直接忽略这一个脚本，而不是无休止地刷屏刷错误。",
		"Script Error Limit" => "脚本报错上限",
		"How many consecutive errors before a script's repeated error reports are silenced (the script keeps running). 0 = never silence, every error is printed. (Only applies while the toggle above is on.)" => "一个脚本连续报错多少次后不再重复刷屏（脚本本身继续运行）。0 = 永不静默，每条报错照常显示。（仅当上面开关开启时生效）",
		"Extra Settings" => "额外设置",
		"Extra Settings Menu" => "额外设置菜单",
		"Lua Font" => "Lua字体",
		"Default TTF" => "默认 TTF",
		"Language TTF" => "语言 TTF",
		"Bot Flickering Effect" => "Bot闪烁效果",
		"Show Side HUD" => "显示左侧HUD",
		"Old Mods Menu" => "旧模组菜单",
		"New Charting State" => "新谱面编辑器",
		"If checked, the new charting state will be used instead of the old one." => "如果选中,将使用新的谱面编辑器而不是旧的谱面编辑器",
		"Multi-file Charts" => "分段谱面",
		"How charts that were split across several files are loaded.
Auto: <song>-0.json, <song>-1.json, ... are played as one song.
Manifest: only the parts listed in <song>.parts.json are merged.
Off: every chart file stays its own difficulty (the stock behavior).
At song select, press M (the on-screen D button on Android) to override this for one song.
Online only promises single-file charts: a segmented chart combined with the huge-chart cache is out of scope and is not validated there." => "被拆成多个文件的谱面如何载入。
自动: <song>-0.json、<song>-1.json… 合并成一首歌播放。
仅清单: 只合并 <song>.parts.json 里列出的分片。
关闭: 每个文件仍是一个独立难度（原版行为）。
在选歌界面按 M（安卓为屏幕上的 D 键）可只对当前歌曲临时切换。
联机只承诺单文件谱面：分段谱面与巨谱缓存叠加的场景不在承诺范围内。",
		"Chart Auto-save" => "谱面自动保存",
		"If checked, chart editors will automatically save backups and create autosave data (also when entering Playtest). Unchecked by default so your chart is NEVER saved without you pressing Save manually." => "如果选中，谱面编辑器将自动保存备份并创建自动保存数据（进入试玩时也会保存）。默认关闭，这样你的谱面在你手动按下保存之前绝不会被自动保存。",
		"Old Pause Menu" => "旧版暂停界面",
		"If checked, the old 0.6.3-style pause menu with Alphabet list will be used instead of the new acrylic one." => "如果选中，将使用旧版 0.6.3 风格的 Alphabet 列表暂停菜单，而非新版毛玻璃样式。",
		"Freeplay Auto Music" => "自由选曲自动播放",
		"If enabled, Freeplay automatically plays the selected song's background music, following your selection." => "启用后，进入自由选曲时自动播放当前选中歌曲的背景音乐，切换歌曲时也会跟随切换。",
		"Auto-Extract Assets" => "自动解压资源",
		"If enabled, the game will automatically extract necessary assets from the APK on first launch.
Disable this if you have manually placed assets and want faster startup." => "启用后，游戏将在首次启动时自动从APK中解压必要的资源文件。
如果你已手动放置了资源文件并希望加快启动速度，可关闭此选项。",
		"Adaptive Resolution" => "自适应分辨率",
		"Instead of the locked 1280x720, automatically adapt to the device's maximum resolution,
filling the whole screen with sharper visuals.
Takes effect after restarting the game.
May lower performance on weak devices." => "不再锁定 1280x720，而是自动适配该设备的最大分辨率，
画面填满整个屏幕且更清晰。
重启游戏后生效。
在低性能设备上可能会降低帧率。",
		"Native Input Dialog" => "原生输入对话框",
		"When enabled, clicking a text box will open a native OS input window, fixing IME candidate/override window not showing." => "开启后，点击文本框将打开原生系统输入窗口，修复输入法候选词/预选框不显示的问题。",
		"Backup & Restore Menu" => "备份与恢复菜单",
		"Save everything to one file, or put a file back" => "把所有东西存成一个文件，或者把一个文件恢复回来",
		"Backup Data" => "备份数据",
		"Write all game data (settings, key binds, scores, history and replays) to one .SEB file.
You pick where it goes." => "把所有游戏数据（设置、按键、分数、成绩历史与回放）写进一个 .SEB 文件。
文件放在哪里由你选择。",
		"Restore Data" => "恢复数据",
		"Load a previously created .SEB file and replace the current game data with it.
The file is checked completely before anything is touched." => "载入之前创建的 .SEB 文件，用它替换当前的游戏数据。
在改动任何东西之前，会先完整检查文件。",
		"Backups contain every setting, key bind, high score, score history entry, replay, achievement and week progress - the whole save.
One .SEB file. Restoring asks first and always writes a safety copy of your current data." => "备份包含：全部设置、按键、最高分、成绩历史与回放、成就和周目进度 —— 整个存档都在里面。
只有一个 .SEB 文件。恢复前会先确认，并且一定会先给当前数据做一份安全备份。",
		"Choose what to do." => "请选择要做什么。",
		"ENTER / A  ->  choose this" => "回车 / A  →  选择这一项",
		"Left / Right: choose   ENTER: confirm   ESC: back" => "左 / 右：选择   回车：确认   ESC：返回",
		"Automatic safety copies: {dir} ({count})" => "自动安全备份：{dir}（{count} 份）",
		"Automatic safety copies are kept in {dir}" => "自动安全备份会保存在 {dir}",
		"unknown" => "未知",
		"old backup format" => "旧版备份格式",
		"Collecting game data..." => "正在收集游戏数据……",
		"Select a backup file..." => "请选择备份文件……",
		"Checking the backup file..." => "正在检查备份文件……",
		"Reading the backup..." => "正在读取备份……",
		"Restoring data..." => "正在恢复数据……",
		"a safety copy is written first" => "会先写一份安全备份",
		"Restored. Reloading the game..." => "已恢复，正在重新载入游戏……",
		"Data restored." => "数据已恢复。",
		"{fields} save entries and {scores} score files restored; {removed} old score files removed." => "已恢复 {fields} 个存档字段、{scores} 个成绩文件，并移除了 {removed} 个旧成绩文件。",
		"Data was restored, but the running game could not reload it:
{error}

Restart the game to use the restored data." => "数据已经恢复，但当前运行中的游戏没能重新载入它：
{error}

请重启游戏以使用恢复后的数据。",
		"CLOSE" => "关闭",
		"Cancelled." => "已取消。",
		"Yes" => "是",
		"No" => "否",
		"Backup Now" => "立即备份",
		"Later" => "稍后",
		"Backup Successful" => "备份成功",
		"Game data has been backed up.

File:
{path}

Size: {size}" => "游戏数据已备份。

文件：
{path}

大小：{size}",
		"Backup saved." => "备份已保存。",
		"Backup Failed" => "备份失败",
		"Failed to save backup!" => "备份失败！",
		"The backup file could not be written." => "备份文件写入失败。",
		"The selected file is empty or invalid." => "所选文件为空或无效。",
		"The selected file is not a valid backup file, or it has been damaged." => "所选文件不是有效的备份文件，或者已经损坏。",
		"An error occurred while reading the file." => "读取文件时发生错误。",
		"Restore failed." => "恢复失败。",
		"Restore Data?" => "恢复数据？",
		"This will overwrite ALL current game data (settings, key binds, scores, history and replays) with the backup.

Date: {date}
Engine: {engine}
Contains: {fields} save entries, {scores} score files ({size})

A safety copy of your current data is written to:
{safety}

Continue?" => "此操作会用备份中的数据覆盖当前的全部游戏数据（设置、按键、分数、成绩历史与回放）。

备份日期：{date}
引擎版本：{engine}
包含：{fields} 个存档字段、{scores} 个成绩文件（{size}）

当前数据会先备份到：
{safety}

确定继续吗？",
		"Restore Successful" => "恢复成功",
		"Game data has been successfully restored!" => "游戏数据已成功恢复！",
		"Important: Data Backup Recommended" => "重要提示：建议备份数据",
		"Your game data (scores, settings, progress) is stored in the app's internal storage.

If you uninstall or reinstall the game, ALL data may be permanently lost!

We strongly recommend creating a backup now to save your progress.

Would you like to create a backup now?" => "您的游戏数据（分数、设置、进度）存储在应用内部存储中。

如果您卸载或重装游戏，所有数据可能会永久丢失！

强烈建议现在创建一份备份来保存您的进度。

要现在创建备份吗？",
		"Gameplay Settings" => "游玩设置",
		"Gameplay Settings Menu" => "游玩设置菜单",
		"Controller Mode" => "手柄模式",
		"Engine Compatibility" => "引擎兼容模式",
		"Auto" => "自动",
		"0.7.3 Compatibility Mode" => "0.7.3兼容模式",
		"Hscript Error Handling" => "Hscript错误处理",
		"Downscroll" => "下落式",
		"Middlescroll" => "Note居中",
		"Keyboard Feedback" => "小键盘",
		"Save Replay Data" => "保存回放数据",
		"Opponent Notes" => "显示对手Note",
		"Ghost Tapping" => "允许空敲",
		"Disable Reset Button" => "禁用重置",
		"Smooth HP Bar" => "平滑血条",
		"Note Underlay Opacity" => "Note黑色轨道透明度",
		"Hitsound Volume" => "击中音效音量",
		"Rating Offset" => "偏移",
		"Sick! Hit Window" => "Sick判定区间",
		"Good! Hit Window" => "Good判定区间",
		"Bad! Hit Window" => "Bad判定区间",
		"Safe Frames" => "容错判定帧",
		"Sustains as One Note" => "长条视为一个音符",
		"WR Mode" => "WR 模式",
		"If checked, fake note volumes (Change Note Multiplier)\nare ignored: totals only count real chart notes.\nTurn this on when submitting a world record." => "开启后忽略假物量（Change Note Multiplier），\n物量只统计谱面真实颗数。\n申报世界纪录时请开启。",
		"Low Quality" => "低质量",
		"Anti-Aliasing" => "全局抗锯齿",
		"Shaders" => "着色器",
		"GPU Caching" => "GPU缓存",
		"Preload Assets" => "预加载资源",
		"Update Framerate" => "更新帧率",
		"Draw Framerate" => "渲染帧率",
		"Windowed Mode" => "窗口模式",
		"Windowed" => "窗口化",
		"Fullscreen" => "全屏",
		"Borderless" => "无边框",
		"Close Animation" => "关闭动画",
		"Off" => "关闭",
		"Squeeze" => "挤压",
		"Zoom" => "缩放",
		"Drop" => "下坠",
		"Slide" => "滑动",
		"Close Animation Speed" => "关闭动画速度",
		"Run in Background" => "后台运行",
		"If checked, the game will continue running even when minimized or unfocused.
Overrides Auto Pause setting." => "如果选中，游戏最小化或失去焦点时仍会继续运行。
覆盖自动暂停设置。",
		"Background Dim" => "后台减弱",
		"If checked, the game will reduce volume when unfocused.
Only works when Run in Background is enabled." => "如果选中，游戏失去焦点时会自动降低音量。
仅在启用后台运行时有效。",
		"Graphics Settings" => "图形设置",
		"Graphics Settings Menu" => "图形设置菜单",
		"Note Splashes" => "显示完美击中Note的粒子",
		"Note Skin" => "Note 皮肤",
		"Default" => "默认",
		"Note Style" => "Note 风格",
		"Old" => "旧版",
		"New" => "新版",
		"Note RGB Shader" => "Note RGB 染色",
		"Follow Chart" => "跟随谱面",
		"On" => "开启",
		"Splash Skin" => "溅射皮肤",
		"Hide HUD" => "隐藏大部分HUD",
		"Rendering mode" => "渲染模式",
		"Record mode" => "录制模式",
		"Rendering Mode" => "渲染模式开关",
		"If checked, the next song you play is rendered frame by frame into an MP4 instead of being played with audio. Requires ffmpeg.exe next to the game executable." => "选中后，下一首歌会被逐帧渲染成 MP4，而不是带音频正常游玩。需要把 ffmpeg.exe 放在游戏程序同目录。",
		"Rendering Framerate" => "渲染的帧率",
		"The framerate of the output video.\nThis is NOT the game framerate: raising the game max framerate only makes rendering faster, it never changes the video framerate." => "输出视频的帧率。\n这不是游戏帧率：把游戏最大帧率调高只会让渲染更快，永远不会改变视频帧率。",
		"Unlock Framerate" => "渲染时解除帧率上限",
		"If checked, the framerate is uncapped while rendering, so frames are produced as fast as the machine can." => "选中后渲染期间不限制帧率，机器能画多快就画多快。",
		"Video Bitrate" => "视频码率",
		"Bitrate of the output video." => "输出视频的码率。",
		"Video Encoder" => "视频编码器",
		"Which video encoder to use. They differ in speed and quality." => "选择视频编码器，不同编码器在编码速度与画质上有差异。",
		"Output Path" => "输出路径",
		"Where the finished video is placed. Changing this is not available yet." => "成品视频的存放位置。当前暂不支持修改。",
		"Classic Rendering Mode" => "经典渲染模式",
		"If checked, frames are saved as image files instead of being piped into the encoder." => "选中后逐帧保存为图片文件，而不是直接送进编码器。",
		"Lossless Screenshots" => "无损截图（PNG）",
		"Classic mode only: save frames as PNG instead of JPEG." => "仅经典模式：保存为 PNG 而不是 JPEG。",
		"JPEG Quality" => "JPEG 质量",
		"Classic mode only: JPEG quality of the saved frames." => "仅经典模式：保存帧的 JPEG 质量。",
		"Garbage Collection Rate" => "渲染时 GC 间隔",
		"While rendering, force a garbage collection every N seconds. 0 = never." => "渲染期间每 N 秒强制回收一次内存，0 = 从不。",
		"Detailed Results Display" => "详细结果显示（左侧栏）",
		"If checked, the detailed stats (Hits, Combo, Perfect/Sick/Good/Bad/Shit/Miss, NPS) are shown on the left side of the screen. Off by default." => "如果选中，屏幕左侧会显示详细统计：命中数、连击、Perfect/Sick/Good/Bad/Shit/Miss 以及 NPS。默认关闭，关闭时左侧整列不显示，也不做物量统计。",
		"Rating Popup" => "判定弹图",
		"Toggle the rating popup (\"PERFECT\" etc). On = show, Off = hide." => "判定评级弹图开关。开 = 显示，关 = 隐藏。",
		"Combo Popup" => "连击弹窗",
		"Toggle the combo art and the combo number. On = show, Off = hide." => "连击美术字与连击数字开关。开 = 显示，关 = 隐藏。",
		"Combo Shows Total Notes" => "连击改为总和物量",
		"ON (auto-play only): combo counts your notes + opponent notes, and opponent-only moments pop the combo number without a rating icon. OFF: vanilla behaviour (combo = your notes only). Hand play is never affected." => "开（仅自动播放生效）：连击数 = 自己物量 + 对方物量，对手侧只弹连击数字、不弹评级图标。关：原版口径（连击只算自己的音符）。手打永远不受影响。",
		"All Notes" => "全部音符",
		"Toggle drawing all notes (arrows). On = show, Off = hide everything." => "所有音符（箭头）的绘制开关。开 = 显示，关 = 全部隐藏。",
		"Show Memory Usage" => "显示最高内存",
		"If checked, the second line of the FPS panel (the Memory line, right under FPS) turns into \"Memory:540.14MB / 1.14GB\": current heap usage first, this song peak after the slash. Off by default." => "如果选中，左上角 FPS 面板的第二行（也就是 Memory 那一行）会改成「Memory:当前 / 本首峰值」，斜杠前是本首歌现在的堆占用，斜杠后是本首歌的最高占用。默认关闭，关闭时仍是原来的单值 Memory。",
		"Time Bar Type" => "时间条类型",
		"Time Left" => "剩余时间",
		"Time Elapsed" => "已用时间",
		"Song Name" => "歌曲名",
		"Disabled" => "关闭",
		"Flashing Lights" => "闪烁效果(如果您对闪光灯敏感,请取消勾选)",
		"Camera Zooms" => "游戏内镜头缩放",
		"Score Text Zoom on Hit" => "得分文本缩放",
		"Health Bar Transparency" => "血条透明度",
		"Show Funkin Points Counter" => "显示Funkin点数计数器",
		"FP V5 Preview" => "FP V5预览",
		"FPS Counter" => "显示FPS",
		"Pause Screen Song" => "暂停音乐",
		"Check for Updates" => "检查更新",
		"Check for Prereleases" => "检查预发布版本",
		"Combo Stacking" => "评分图标堆叠",
		"Separate Update/Draw" => "渲染与更新分离",
		"Separates rendering from game logic so they can run at different speeds.
Game logic stays at your set framerate while rendering can go higher.
May improve FPS on high-refresh monitors without breaking physics." => "将渲染和更新分离，让它们可以独立运行。
游戏逻辑保持在设定帧率，渲染帧率可以跑得更高。
在高刷新率屏幕上可能会提高帧数，且不影响物理和动画速度。",
		"Threaded Rendering" => "多线程渲染",
		"If enabled, moves rendering work to a separate thread.
Can improve performance on multi-core CPUs.
Requires game restart to take full effect." => "如果启用，将渲染工作移入独立线程执行。
在多核 CPU 上可以提高性能。
需要重启游戏才能完全生效。",
		"High Performance Mode" => "高性能模式",
		"If enabled, removes the update accumulation cap
for maximum update rate. Automatically enables
Separate Update/Draw mode. No threading issues." => "如果启用，移除 Update 累积上限，
允许游戏以最大速度运行更新逻辑。
自动启用分离 Update/Draw 模式。无线程安全问题。",
		"Left" => "左键",
		"Down" => "下键",
		"Up" => "上键",
		"Right" => "右键",
		"Reset" => "重置",
		"Accept" => "确认",
		"Back" => "返回",
		"Pause" => "暂停",
		"Mute" => "静音",
		"Key 1" => "调试键1",
		"Key 2" => "调试键2",
		"Reset to Default Keys" => "重置为默认按键",
		"Rebinding" => "正在绑定",
		"Hold ESC to Cancel
Hold Backspace to Delete" => "按 ESC 取消
按 Backspace 删除",
		"If you pressed Accept in Gamepad mode and nothing happened…
next time don't come to this setting without a controller!" => "如果用手柄模式按了确认却没用……
下次别不带手柄就来这个设置了！",
		"Press count: {1}" => "第 {1} 次按了哦",
		"Hue    Saturation  Brightness" => "色相    饱和度  亮度",
		"Trace Console" => "Trace 控制台",
		"Enable the Trace Console for real-time debug output monitoring with colored, multilingual trace messages." => "启用 Trace 控制台，实时查看带颜色和多语言支持的调试输出。",
		"Trace Console Level" => "Trace 控制台级别",
		"Set the minimum trace level shown in console. DEBUG shows all traces, ERROR only shows errors." => "设置控制台显示的 Trace 最低级别。DEBUG 显示全部，ERROR 仅显示错误。",
		"Trace console output enabled." => "Trace 控制台输出已启用。",
		"Trace console output disabled." => "Trace 控制台输出已禁用。",
		"[Press ENTER]" => "[按 Enter]",
		"Clear Image Cache" => "清除图片缓存",
		"Press ENTER to release all unused cached images from memory.
Images still used by a sprite are never touched." => "按 Enter 释放内存中所有未使用的缓存图片。
仍被精灵使用的图片不会被动到。",
		"Image Cache" => "图片缓存",
		"Released {n} graphics (~{mb} MB)." => "已释放 {n} 张图片（约 {mb} MB）。",
		"No unused cached images to release." => "没有可释放的缓存图片。",
		"Touch Support" => "触屏支持",
		"Bring the Android mobile controls (virtual pad / hitbox) to PC, usable with mouse or touchscreen.
Mode and layout can be changed in the Touch Controls menu." => "把安卓移动端的控件（虚拟按键/Hitbox）带到电脑上，可用鼠标或触屏操作。
模式和布局可在“触屏控制”菜单中修改。",
		"Touch Controls" => "触屏控制",
		"Android Settings" => "安卓设置",
		"Android Settings Menu" => "安卓设置菜单",
		"Hitbox Extra Buttons" => "Hitbox额外按钮",
		"If enabled, shows extra SPACE and SHIFT buttons on the hitbox.
Disable to hide them." => "启用后，将在Hitbox上显示额外的SPACE和SHIFT按钮。
关闭以隐藏它们。",
		"Extra Buttons Position" => "额外按钮位置",
		"Bottom" => "底部",
		"Top" => "顶部",
		"Choose where the extra SPACE/SHIFT buttons appear:
Bottom (default) or Top." => "选择额外SPACE/SHIFT按钮的显示位置：
底部（默认）或顶部。",
		"Hitbox Press Opacity" => "Hitbox按下透明度",
		"How visible the hitbox blocks become while you are pressing them.
The blocks stay fully transparent when not pressed." => "按下Hitbox色块时显示的透明度。
未按下时色块保持完全透明。",
		"Hitbox Borders" => "Hitbox色块边框",
		"Show thin borders around each hitbox block.
Helps you locate the tap zones even when the blocks are transparent." => "在每个Hitbox色块周围显示细边框。
即使色块透明也能帮助定位触摸区域。",
		"Mobile Controls Opacity" => "移动控件不透明度",
		"How transparent the virtual pad buttons are when not pressed." => "虚拟按键未按下时的透明程度。",
		"Keyboard Display" => "键盘显示",
		"Storage Type" => "存储类型",
		"External Data" => "外部数据目录（默认）",
		"External (legacy)" => "外部存储（旧版）",
		"OBB Expansion" => "OBB 扩展包",
		"External Media" => "外部媒体目录",
		"Choose how the game accesses storage.
EXTERNAL_DATA (safest) → /Android/data/<package>/files
EXTERNAL (legacy) → /storage/emulated/0/.<game>
EXTERNAL_OBB → /Android/obb/<package>
EXTERNAL_MEDIA → /Android/media/<package>

If the selected path fails, the game falls back automatically." => "选择游戏访问存储的方式。
EXTERNAL_DATA（最安全）→ /Android/data/<package>/files
EXTERNAL（旧版）→ /storage/emulated/0/.<game>
EXTERNAL_OBB → /Android/obb/<package>
EXTERNAL_MEDIA → /Android/media/<package>

如果所选路径不可用，游戏会自动回退。",
		"Extreme-chart switch: forces botplay and settles dense sections as data,
so millions of notes stay playable. Off = stock behavior.
Online disables it automatically." => "极限谱面开关：强制 botplay，密集段走数据级结算，百万级音符也能流畅。关闭 = 原版行为。
联机时自动关闭。",
		"Reuse Script Callback Arguments" => "复用脚本回调参数",
		"Reuses one argument array for script callbacks instead of allocating one per hit.
Stops the GC stutter on dense charts. Off = stock per-hit allocation.
Online disables it automatically." => "脚本回调复用同一个参数数组，不再每次新建。消除密集谱面的 GC 卡顿。
关闭 = 每次都重新分配，与原版一致。
联机时自动关闭。",
		"Performance Mode" => "性能模式",
		"Master switch for extreme-chart optimizations. Off = stock gameplay.
Only enable on absurd-NPS charts; online disables it automatically." => "极限谱面优化总开关。关闭 = 原版行为，仅建议极端高 NPS 谱面开启；联机自动关闭。",
		"Stock Event Drain" => "原版事件排干 (脚本兼容)",
		"OFF (default): fired chart events stay in eventNotes and a cursor walks past them,
so draining a whole song is O(N) instead of O(N^2).
ON = stock Array.shift(): every fired event leaves the array, so a script that reads
or edits eventNotes sees exactly the old contents." => "关闭(默认): 已触发的事件留在 eventNotes 里由游标跳过, 一首歌的排干成本从 O(N^2) 降到 O(N)。
开启 = 原版 Array.shift(): 已触发事件真正离开数组, 脚本读/改 eventNotes 得到的内容与旧版逐元素一致。",
		"Stock BPM Lookup Objects" => "原版 BPM 查询对象 (脚本兼容)",
		"OFF (default): Conductor.getBPMFromSeconds() reuses one object when no BPM
change is in effect, so a call allocates nothing.
ON = stock behaviour: a fresh object every call, so an HScript holding two results
keeps them independent. The binary search stays on in both modes." => "关闭(默认): 没有 BPM 变化生效时 Conductor.getBPMFromSeconds() 复用同一个对象, 每次调用零分配。
开启 = 原版行为: 每次调用新建对象, HScript 跨两次调用持有结果时互不影响。二分查找两种模式都启用。",
		"Bulk Skip Old Notes" => "批量跳过过期音符",
		"Bulk-skips already expired notes to avoid spawn-then-miss churn.
Auto-disabled with Lua/HScript, replay or online." => "批量跳过已过期音符，避免“生成后立即 Miss”的回收风暴。
有 Lua/HScript、回放或联机时自动关闭。",
		"Fast Note Sorting" => "快速音符排序",
		"Sorts only visible/alive notes each frame. Turn off if a mod needs
the full group order; online disables it automatically." => "每帧只排序可见且存活的音符。模组若依赖完整组顺序请关闭；联机自动关闭。",
		"Max Simultaneous Notes" => "最大同屏音符数",
		"Maximum notes alive at once. 0 = unlimited (high-end machines only).
Higher values cost more CPU/GPU and memory.
Online disables this cap automatically." => "同屏最多存活的音符数。0 = 不限（仅高端机器）。数值越高越吃 CPU/GPU/内存。
联机时自动关闭该上限。",
		"Huge Chart Cache" => "超大谱面缓存",
		"Caches the note list of huge charts (64 MB+) so re-entering skips parsing
and folding. Off always re-reads the chart file." => "缓存超大谱面（64 MB 以上）的 note 列表，重复进曲免去解析与折叠。
关闭后每次都重新读取谱面文件。",
		"Compress the Chart Cache" => "压缩谱面缓存",
		"Compresses the cached note list (290 MB -> 2 MB measured), costing about
one second per load/save. Off = fastest load, more disk." => "压缩缓存的 note 列表（实测 290 MB → 2 MB），代价是每次读写多约 1 秒。
不在意磁盘占用可关闭以换取最快加载。",
		"Clear the Chart Cache" => "清除谱面缓存",
		"Press ENTER to delete every cached note list. Do this after editing a chart
in place if the tool preserved its size and timestamp." => "按 Enter 删除所有已缓存的谱面 note 列表。
若原地改谱的工具保留了文件大小与时间戳，请手动清理。",
		"Chart Cache" => "谱面缓存",
		"Deleted every cached chart note list (~{mb} MB)." => "已删除全部缓存的谱面 note 列表（约 {mb} MB）。",
		"Disable GC During Song" => "游玩时禁用 GC",
		"Disables hxcpp garbage collection while playing.
Trades memory for stable frame time (H-Slice style).
Re-enabled automatically when leaving the song. Use with care." => "游玩时禁用 hxcpp 垃圾回收，用内存换稳定帧时间，离开歌曲后自动恢复。请谨慎使用。",
		"Texture RAM Release" => "纹理内存释放",
		"After a large image (>=512x512) is uploaded to the GPU, its CPU pixel copy is released.
Reading pixels again transparently re-decodes it; rendering stays identical.
This never destroys graphics or forces GC, so it is safe on every device." => "大图（≥512×512）上传到显卡后释放其CPU像素副本，需要读像素时自动重新解码。
渲染完全不变，也不会销毁图片或强制GC，各设备上都更稳定。",
		"General" => "通用",
		"Audio" => "音频",
		"Advanced" => "高级",
		"Language" => "语言",
		"English" => "英文",
		"Simplified Chinese" => "简体中文",
		"Traditional Chinese" => "繁体中文",
		"General Settings" => "通用设置",
		"Audio Settings" => "音频设置",
		"Storage Location Warning" => "存储位置提示",
		"Warn once at launch when the game's data is not kept on the public root directory (/storage/emulated/0/.<game>), where mods, saves and the file manager can see it." => "启动时如果游戏数据不在公共根目录（/storage/emulated/0/.<游戏名>），只提示一次；只有该目录才能被文件管理器、mod 与存档找到。",
		"Note Optimisation" => "Note 优化",
		"Script Optimisation" => "脚本优化",
		"Show the Notice Again" => "再看一次免责说明",
		"Show the note-optimisation disclaimer again." => "不重启游戏，重新显示一次 Note 优化免责说明。",
		"Version Watermark" => "版本水印",
		"Show a small version + build watermark in the bottom-right corner of the menus.
Hidden automatically while a song is playing; it never takes any input." => "在菜单右下角显示一行很小的「版本号 + 构建标识」水印。
游玩歌曲时自动隐藏；不接收任何输入。",
		"Test Build" => "测试版",
		"Test build - {version} ({build}).
This version is still in development: features may be incomplete or change at any time, and save data may change format between builds.
Keep a backup of anything you care about." => "测试版 —— {version}（{build}）。
本版本仍在开发中：功能可能不完整、随时会改动，存档格式也可能在版本之间变化。
请对自己在意的东西做好备份。",
		"Continue" => "继续",
		"Press ENTER / SPACE, or click Continue" => "按回车 / 空格，或点击「继续」",
		"Note optimisation - read this first
The note optimisation in this engine is a side feature, not a product. It exists so that enormous charts (tens of millions of notes) can at least be played; it was not written by a dedicated note-optimisation project and does not try to match one.
If it is slower or rougher than such an engine, that is expected. Please use that engine instead of filing a complaint here.
(Shown once per launch, when this page is opened.)" => "Note 优化 —— 先看这里
本引擎的 Note 优化是附属功能，不是产品。它只是为了让上千万音符的谱面至少能跑起来，并非由专门做 Note 优化的项目所做，也不打算和它们比。
比专门引擎慢或者更糙都属于正常。觉得不好用，请去用那个引擎，别来找我。
（每次启动游戏、第一次打开本页时出现一次。）",
		"Got it" => "我知道了",
		"Extracting game files..." => "正在解压游戏文件…",
		"Preparing…" => "正在准备…",
		"Loading graphics…" => "正在加载图形资源…",
		"Caching sounds…" => "正在缓存音频…",
		"Ready" => "准备完成",
		"Still extracting, please wait..." => "仍在解压，请稍候…",
		"Assets Not Extracted" => "资源尚未解压",
		"The game files have not been extracted yet, but \"Auto-Extract Assets\" is turned off.

Settings, language and image files will be missing or broken.

Extract now, or enable the option in Android Settings." => "游戏文件尚未解压，但「自动解压资源」已关闭。

设置、语言与图片文件会缺失或出错。

请选择「立即解压」，或在安卓设置中重新开启该选项。",
		"Extract now" => "立即解压",
		"Continue anyway" => "仍然继续",
		"Extraction Failed" => "解压失败",
		"Some game files could not be extracted.

{reason}

Log: {path}" => "部分游戏文件解压失败。

{reason}

日志：{path}",
		"Retry now?" => "现在重试？",
		"The game will continue with missing files; some content may be broken." => "游戏将带着缺失文件继续运行，部分内容可能异常。",
		"The game's data is not stored on the public root directory.

The file manager, mods and saves cannot find it.

Selected type: {type}
Actually in use: {path}

Open Settings -> Android Settings and choose \"EXTERNAL\" so the data is kept in /storage/emulated/0/.<game>." => "游戏数据不在公共根目录。

文件管理器、mod 与存档都找不到它。

所选类型：{type}
实际使用：{path}

请到「设置 → 安卓设置」把存储类型改为 EXTERNAL，数据才会保存在 /storage/emulated/0/.<游戏名>。",
		"Open Settings" => "去设置",
		"Don't show again" => "不再提示",
		"OK" => "确定",
		"Render Video" => "渲染视频",
		"Records the current song to a video file.
Turn on \"Render on Song Start\" in Options -> Render Video; no hotkey is used.
Encoding is done by ffmpeg, which must be reachable on PATH." => "把当前歌曲录制成视频文件。
在「设置 → Render Video」里打开「进歌自动录制」即可，不需要快捷键。
编码由 ffmpeg 完成，需要在 PATH 中能找到 ffmpeg.exe。",
		"Preview Render" => "预览渲染",
		"Runs everything a real render does (fixed timestep, per-frame capture)
but writes no file. Use it to check timing before encoding." => "完整执行真实渲染的所有步骤（固定时间步长、逐帧截取），
但不写文件。用来在正式编码前确认帧率是否跟得上。",
		"Render Framerate" => "渲染帧率",
		"Frames per second the video is captured and encoded at. Free choice, 15 to 480.
While rendering, the game is pinned to this rate and every captured frame stands
for exactly 1/fps of song time, so the video is always as long as the song even
if your PC cannot hold the rate.
Set it to a rate your PC can actually draw at for smooth footage." => "视频截取与编码使用的帧率，15 到 480 自由选择。
渲染期间游戏会被钉在这个帧率上，每一帧正好代表 1/帧率 的歌曲时间，
所以即使电脑跑不满这个帧率，视频长度也永远等于歌曲长度（不会倍速）。
想要画面真正顺滑，请设成电脑实际画得出的帧率。",
		"Render Codec" => "渲染编码器",
		"Encoder used when rendering a video.
GPU encoders (NVENC/AMF/QSV) need a supported GPU and ffmpeg build.
VP8/VP9 write .webm, everything else .mp4." => "渲染视频时使用的编码器。
GPU 编码器（NVENC/AMF/QSV）需要显卡与 ffmpeg 都支持。
VP8/VP9 输出 .webm，其余输出 .mp4。",
		"Rate Control" => "码率控制方式",
		"CRF/CQP: constant quality (use Render Quality below).
VBR: target bitrate. CBR: fixed bitrate, predictable file size." => "CRF/CQP：恒定质量（用下面的「渲染质量」）。
VBR：目标码率。CBR：固定码率，文件大小可预测。",
		"Render Quality" => "渲染质量",
		"Quality for CRF/CQP. Lower = better quality and bigger file.
18 is visually near-lossless; 0 is lossless." => "CRF/CQP 模式下的质量。数值越小画质越好、文件越大。
18 已接近无损，0 为无损。",
		"Render Bitrate" => "渲染码率",
		"Target bitrate in Mbit/s, used by the VBR and CBR rate modes.
12 is good for 1080p60; raise it for 1440p/4K." => "VBR / CBR 模式使用的目标码率，单位 Mbit/s。
1080p60 用 12 即可，1440p/4K 请调高。",
		"Render Buffer" => "渲染缓冲帧数",
		"How many frames may wait for the encoder before frames are dropped.
This is what caps render memory (frames x width x height x 4 bytes).
Raise it if frames drop on a slow encoder; lower it to use less RAM." => "允许等待编码器的帧数，超过就丢帧。
这是渲染内存的上限（帧数 × 宽 × 高 × 4 字节）。
编码器慢导致丢帧时调高；想省内存就调低。",
		"Render Audio" => "渲染音频",
		"Mixes the song's Inst / Voices tracks into the rendered video.
When no audio file can be found (an embedded-only song, for example) the video
will have no sound." => "把歌曲的 Inst / Voices 音轨混入渲染出的视频。
找不到音频文件时（例如歌曲只存在于打包资源里）视频将没有声音。",
		"Render on Song Start" => "进歌自动录制",
		"When on, recording starts automatically the moment a song starts - no hotkey.
It stops by itself when the song ends, or when you leave the song.
Output goes to the render_video folder next to the game." => "开启后,歌曲一开始就自动开始录制,不需要任何快捷键。
歌曲结束或离开歌曲时会自动停止。
成品输出到游戏目录下的 render_video 文件夹。",
		"Hit Timing (ms)" => "打击误差（ms）",
		"If unchecked, the \"+12.3ms\" / \"Miss\" timing readout that pops up on every hit is hidden.
It follows Hide HUD as well, so it is already hidden while the HUD is off." => "取消勾选后，每次判定时弹出的\"+12.3ms\" / \"Miss\" 误差文字会被隐藏。
它同时受「隐藏 HUD」控制，HUD 关闭时本来就不会显示。",
		"Song & Version Text" => "曲名与版本号文字",
		"If unchecked, the bottom-left line with the song name, the difficulty and the engine versions is hidden.
This is a separate switch from Hit Timing (ms)." => "取消勾选后，歌曲左下角那行「曲名 难度 - 引擎版本号」会被隐藏。
这个开关和「打击误差（ms）」是两个独立设置。",
		"State Transition" => "切屏动画",
		"How the game moves from one screen to the next.
Wipe: a black shutter sweeps down the screen and pauses on black for a moment (default).
Fade: a plain full-screen fade.
Off: no animation, screens swap instantly." => "切换界面时的过渡动画。
黑幕擦除：黑幕从上往下扫过屏幕，并短暂停在全黑（默认）。
淡入淡出：整屏黑场淡入淡出。
关闭：不做动画，瞬间切换。",
		"Wipe" => "黑幕擦除",
		"Fade" => "淡入淡出",
		"Auto Pause" => "自动暂停",
		"If checked, the game automatically pauses if the screen isn't on focus." => "勾选后，窗口失去焦点时游戏会自动暂停。",
		"Good Hit Window" => "Good 判定窗口",
		"Changes the amount of time you have\nfor hitting a \"Good\" in milliseconds." => "调整 \"Good\" 判定的时间窗口（毫秒）。",
		"Bad Hit Window" => "Bad 判定窗口",
		"Changes the amount of time you have\nfor hitting a \"Bad\" in milliseconds." => "调整 \"Bad\" 判定的时间窗口（毫秒）。",
		"Framerate" => "帧率上限",
		"Pretty self explanatory, isn't it?" => "顾名思义，就是帧率上限。",
		"Note Skins:" => "音符皮肤：",
		"Select your prefered Note skin." => "选择你喜欢的音符皮肤。",
		"Note Splashes:" => "打击特效：",
		"Select your prefered Note Splash variation or turn it off." => "选择你喜欢的命中特效样式，或关闭。",
		"Note Splash Opacity" => "打击特效透明度",
		"How much transparent should the Note Splashes be." => "设置命中特效的透明程度。",
		"Time Bar:" => "时间条：",
		"Health Bar Opacity" => "血条透明度",
		"Pause Screen Song:" => "暂停界面音乐：",
		"Discord Rich Presence" => "Discord 状态显示",
		"Uncheck this to prevent accidental leaks, it will hide the Application from your \\\"Playing\\\" box on" => "取消勾选可防止意外泄露，会隐藏\"正在游玩\"状态。",
		"If unchecked, disables the Score text zooming everytime you hit a note." => "取消勾选后，每次击中音符时分数文字不再放大跳动。",
		"Uncheck this to prevent accidental leaks, it will hide the Application from your \"Playing\" box on Discord" => "取消勾选可防止意外泄露，会隐藏 Discord 上的「正在游玩」状态。",
		"If unchecked, Ratings and Combo won't stack, saving on System Memory and making them easier to read" => "取消勾选后，评级和连击不会堆叠，可节省内存并更易读。",
		"Changes how late/early you have to hit for a \"Sick!\" Higher values mean you have to hit later." => "调整打出「Sick!」需要多晚或多早击中。数值越大表示要打得越晚。",
		"If unchecked, disables anti-aliasing, increases performance\nat the cost of sharper visuals." => "如果不勾选，就会禁用抗锯齿；性能会提高，但画面会没那么清晰。",
		"Funny notes does \"Tick!\" when you hit them." => "击中音符时会发出「Tick!」音效。",
		"Changes how late/early you have to hit for a \"Sick!\"\nHigher values mean you have to hit later." => "调整打出「Sick!」需要多晚或多早击中。数值越大表示要打得越晚。",
		"Changes the amount of time you have\nfor hitting a \"Sick!\" in milliseconds." => "改变判定「Sick!」的毫秒区间。",
		"Changes how many frames you have for\nhitting a note earlier or late." => "改变你击中音符时提前或延后的容错帧数。",
		"No description provided." => "未提供说明。",
		"Scroll Type" => "滚动类型",
		"Scroll Speed" => "滚动速度",
		"Playback Rate" => "播放速率",
		"Health Gain Multiplier" => "血量回复倍率",
		"Health Loss Multiplier" => "血量损失倍率",
		"Instakill on Miss" => "失误即死",
		"Practice Mode" => "练习模式",
		"Play Opponent Chart" => "游玩对手谱面",
		"Botplay" => "自动演奏",
		"multiplicative" => "乘法",
		"constant" => "固定",
		"PERSONAL BEST: " => "最佳成绩: ",
		"Press SPACE to listen to the Song / Press CTRL to open the Gameplay Changers Menu / Press RESET to Reset your Score and Accuracy." => "按 空格 试听歌曲 / 按 Ctrl 打开玩法菜单 / 按 Reset 重置分数与准确率。",
		"NORMAL" => "普通",
		"HARD" => "困难",
		"EASY" => "简单",
];

	public static inline function isEn():Bool
	{
		return ClientPrefs.data != null && ClientPrefs.data.lang == 'English';
	}

	public static function t(key:String):String
	{
		var en:Bool = isEn();
		return switch (key)
		{
			case 'opt_title':            en ? 'Optimizations' : '优化设置';
			case 'opt_language':         en ? 'Language' : '语言';
			case 'opt_language_desc':    en ? 'Chinese / English only.' : '仅中文 / English 两种。';
			case 'opt_no_gc':            en ? 'Disable Garbage Collector' : '禁用垃圾回收（提升帧率，占内存）';
			case 'opt_no_gc_desc':
				en ? 'No GC stutter, but memory never goes down. Watch RAM usage on big charts.'
				   : '关掉 GC 停顿，但内存只增不减，大谱面要盯着占用，接近物理内存会闪退。';
			case 'opt_hide_overlap':     en ? 'Invisible overlapped notes:' : '重叠音符隐藏距离：';
			case 'opt_hide_overlap_desc':
				en ? 'Notes closer than this (px) to the nearest note in the same lane are not drawn. 0 = off.'
				   : '同一轨道内距离最近音符小于该像素值的音符不绘制。0 = 关闭。';
			case 'opt_note_limit':       en ? 'Max Rendered Notes:' : '最大渲染音符数：';
			case 'opt_note_limit_desc':
				en ? 'The max amount of notes that the game can render onscreen. To remove this limit, set it to 0. Too low makes notes arrive late. Press ENTER to type a value.'
				   : '同屏能渲染的音符数上限，也就是最大渲染物量。0 = 不限制。设得太低音符会迟到（明显漏键）。左右键调节，按回车可直接输入数字。';
			case 'opt_jump_read':        en ? 'Jump-read generation' : '跳读生成（密集段抽样）';
			case 'opt_jump_read_desc':
				en ? 'ON: in dense sections, spawn notes in timed groups sampled by stride instead of walking every note. Broken chords and missing lanes are avoided by building the whole chord group. OFF: original per-note spawning (dense charts drop to ~30 fps). Requires Super Performance Mode + a full-table (.hcc) cache.'
				   : '开：密集段按「和弦组」等间距抽样生成，不再逐颗走窗口；整组一起建，不会缺轨道。关：回到逐颗生成（亿级谱面掉到约 30 帧）。需要超级性能模式 + 整表 .hcc 缓存。';
			case 'opt_record_mode':      en ? 'Record mode' : '录制模式';
			case 'opt_record_mode_desc':
				en ? 'ON: while you play, the screen is recorded into an MP4 in real time, at the frame rate the game actually runs at. After the song ends you are asked whether to keep it (ENTER = save, ESC = discard). Requires ffmpeg.exe next to the game executable.'
				   : '开：正常游玩的同时把画面实时录成 MP4，帧率就是游戏实际跑的帧率。打完会问是否保存（回车 = 保存，ESC = 不保存）。需要 ffmpeg.exe 放在游戏根目录。';
			case 'opt_record_audio':     en ? 'Record audio' : '录制带声音';
			case 'opt_record_audio_desc':
				en ? 'ON: after the song ends, the Inst/Voices of this song are muxed into the recording (video stream is copied, not re-encoded). Songs without Voices use Inst only. Render mode never gets audio.'
				   : '开：打完把这首歌的 Inst/Voices 合成进录像（画面直接复制、不重编码）。没有人声的歌只用 Inst。渲染模式永远不加声音。';
			case 'opt_render_audio':     en ? 'Add audio after render' : '渲染后加音频';
			case 'opt_render_audio_desc':
				en ? 'OFF by default. Rendering itself stays completely silent — no music is played while frames are being rendered. When this is ON, after the video is fully written the game calls ffmpeg once to mux this song\'s Inst/Voices into it (video stream copied, not re-encoded). Songs without Inst stay silent.'
				   : '默认关闭。渲染过程本身依旧全程静音，不会放音乐。开启后，视频完全写完之后游戏调用一次 ffmpeg，把这首歌的 Inst/Voices 合成进成片（画面直接复制、不重编码）。没有 Inst 的歌保持无声。';
			case 'opt_record_bitrate':   en ? 'Video bitrate:' : '视频码率：';
			case 'opt_record_bitrate_desc':
				en ? 'Bitrate of the output video. Higher = sharper but larger file.' : '输出视频的码率，越大越清晰、文件越大。';
			case 'opt_record_encoder':   en ? 'Video encoder' : '视频编码器';
			case 'opt_record_encoder_desc':
				en ? 'Which encoder to use. They differ in speed and file size.' : '用哪个编码器，速度和体积各不相同。';
			case 'opt_record_path':      en ? 'Output path' : '输出路径';
			case 'opt_record_path_desc':
				en ? 'Where the recording is saved. Folder is created if missing.' : '录像保存到哪里，文件夹不存在会自动创建。';
			case 'opt_record_classic':   en ? 'Classic recording (frame images)' : '经典录制（逐帧存图）';
			case 'opt_record_classic_desc':
				en ? 'ON: every frame is saved as an image during play, then encoded at the end. OFF: frames are piped straight into the encoder (recommended).'
				   : '开：游玩时逐帧存成图片，结束时再合成。关：直接管道喂给编码器（推荐）。';
			case 'opt_record_lossless':  en ? 'Lossless frames (classic only)' : '无损图片（仅经典模式）';
			case 'opt_record_lossless_desc':
				en ? 'Classic mode only: save PNG instead of JPEG. Much larger and slower.' : '仅经典模式：存 PNG 而不是 JPEG，体积大很多、也更慢。';
			case 'opt_record_quality':   en ? 'JPEG quality (classic only):' : 'JPEG 质量（仅经典模式）：';
			case 'opt_record_quality_desc':
				en ? 'Classic mode only: JPEG quality of the saved frames.' : '仅经典模式：存下来的图片质量。';
			case 'opt_record_gc':        en ? 'GC interval while recording:' : '录制时 GC 间隔：';
			case 'opt_record_gc_desc':
				en ? 'While recording, force a garbage collection every N seconds. 0 = never.' : '录制期间每 N 秒强制回收一次内存。0 = 不回收。';
			case 'opt_jump_budget':      en ? 'Jump-read budget / frame:' : '跳读每帧预算：';
			case 'opt_jump_budget_desc':
				en ? 'Max notes built per frame in dense sections. 0 = follow the on-screen note limit. Higher = denser picture, lower = cheaper. Press ENTER to type a value.'
				   : '密集段每帧最多建多少颗。0 = 跟随「最大渲染音符数」。调大画面更密，调小更省 CPU；跳读开关关掉时此项无效。左右键调节，按回车可直接输入数字。';
			case 'opt_sp_better_swallow': en ? 'Better arrow swallow (Normal mode only)' : '更好的吞噬箭头（仅限普通模式）';
			case 'opt_sp_better_swallow_sp': en ? 'Better arrow swallow (Super Perf only)' : '更好的吞噬箭头（仅限超级性能模式）';
			case 'opt_sp_better_swallow_sp_desc':
				en ? 'Only takes effect in Super Performance Mode. Notes that are already past the strum line while still waiting in the spawn queue are dropped immediately instead of being put on screen - this is how JSE swallows notes. Their score was already banked by the batch settle, so nothing is lost and nothing is double-counted. OFF: they are drawn normally.'
				   : '只在超级性能模式下有效。物化出来、已经过了判定线却还堆在队列里的箭头，直接丢掉不再摆出来 —— JSE 就是这么吞的。它们的分数早由批量结算记过账了，不会漏也不会重复计分。关：照常摆出来。普通模式不受这个开关影响。';
			case 'opt_sp_better_swallow_desc':
				en ? 'NORMAL MODE ONLY (ignored when Super Performance Mode is on). ON (default): a note already past the strum line but still stuck in the spawn queue (high NPS / stutter / note limit) is never put on screen - it is settled and scored on the spot, so nothing is lost. This is how JSE swallows notes. OFF: old behaviour, spawned normally and may be missed.'
				   : '仅普通模式生效（开了超级性能模式就不看这个开关）。开（默认）：箭头已经过了判定线、却还堵在生成队列里（高 NPS / 掉帧 / 同屏上限卡住）时，干脆不摆出来了 —— 直接当场结算加分数，一颗都不会漏。这就是 JSE 的吞箭头方式。关：回到旧行为，照常摆出来、照常可能 miss。';
			case 'opt_jump_split':       en ? 'Jump-read quota: per side' : '跳读配额：分侧计算';
			case 'opt_jump_split_desc':
				en ? 'ON: the budget above applies to each side separately (400 wan = 400 wan for you and 400 wan for the opponent). A busy opponent cannot eat your quota - recommended for duet charts. OFF: one shared budget for both sides, split by actual chart density. Default ON.'
				   : '开（默认）：上面的预算按「每侧各自」算 —— 设 400 万就是我这 400 万、对方也 400 万，对方物量再大也吃不掉我的额度，合唱谱不会互相拖垮。关：两侧共用一个预算，按谱面实际密度分配，一侧吃多了另一侧就少。';
			case 'opt_sp_te_draw':       en ? 'TE-style draw skip (experimental)' : 'TE 式绘制跳过（实验）';
			case 'opt_sp_te_draw_desc':
				en ? 'ON: notes are not created one by one. A fixed pool is filled every frame by pixel spacing: skipped notes are simply not drawn, the visible ones stay evenly spaced. Only works with Super Performance Mode + a full-table (.hcc) cache.'
				   : '开：不再逐颗新建箭头对象，每帧按像素间距往固定池里填。被跳过的只是不画，可见的箭头间距恒定、观感连续。仅超级性能模式 + 整表(.hcc)缓存下生效。';
			case 'opt_horizon':          en ? 'Visible-horizon spawn clamp' : '可视地平线收紧';
			case 'opt_horizon_desc':
				en ? 'ON: only build notes that are actually inside the screen travel range (about 250-400 ms ahead), instead of the full 2 s spawn window. Same on-screen limit now all lands on visible arrows, so the chart looks ~8x denser at the same object count and the same fps. OFF: old behaviour (most objects sit off-screen).'
				   : '开：只生成「屏幕上真能看到的那一段」音符（大约向前 250–400ms），而不是原版 2 秒的生成窗口。同样的同屏上限全部花在看得见的箭头上，画面密度约为原来的 8 倍，而对象数与帧率不变。关：保持旧行为（大半对象堆在屏幕外）。';
			case 'opt_horizon_ms':       en ? 'Visible horizon length:' : '可视地平线时长：';
			case 'opt_horizon_ms_desc':
				en ? 'How far ahead a note is created, in ms. 0 = auto (screen height / (0.45 x chart speed), roughly 250-400 ms). Ignored when the clamp above is off. Press ENTER to type a value.'
				   : '音符提前多少毫秒生成。0 = 自动（屏幕高度 ÷ (0.45 × 谱面速度)，大约 250–400ms）。上面的收紧关掉时此项无效。左右键调节，按回车可直接输入数字。';
			case 'opt_cache_label':      en ? 'Cache profile' : '缓存档案';
			case 'opt_cache_label_desc':
				en ? 'Which saved profile to load for a chart. Empty / auto = default. In-game: F7 save new profile, F8 cycle+reload, F9 rename, Delete remove.'
				   : '进入谱面时优先读取哪份缓存档案。选 auto 或留空即默认。游戏内热键：F7 另存为新档案、F8 循环切换并重载、F9 重命名、Delete 删除当前档案。';
			case 'opt_cache':            en ? 'Chart Cache (low RAM)' : '谱面二进制缓存（省内存）';
			case 'opt_cache_desc':
				en ? 'First run converts the chart to a compact binary (mods/cache/*.hcc), later runs spawn notes lazily. Cuts RAM from 10GB to ~1GB on huge charts.'
				   : '首次进谱会转成紧凑二进制（mods/cache/*.hcc），之后直接读表并按时间窗口懒生成音符。超大谱面内存从 10GB 级降到 1GB 级。';
			case 'opt_diag_clusters':    en ? 'Chord integrity diagnostic' : '和弦完整性诊断';
			case 'opt_diag_clusters_desc':
				en ? 'ON: when a cached chart loads, scan the note table and write diag_clusters.txt (ms-cluster lane occupancy / duplicate lanes). Off by default; costs one extra pass over the table.'
				   : '开：进谱（走缓存）时扫描音符表，写出 diag_clusters.txt（同一毫秒内各 lane 的占用/重复统计）。默认关；开启后进谱会多扫一遍表。';
			case 'opt_throttle':         en ? 'Settle & HUD throttle' : '结算与HUD节流';
			case 'opt_throttle_desc':
				en ? 'ON: rating/HUD refresh at most every 33ms (fastest). OFF: settle every note exactly like vanilla.'
				   : '开：评级与HUD最多每 33ms 刷新一次（最省）。关：每颗音符都立刻结算，和原版一致（最准也最费）。';
			case 'opt_sort_spawn':       en ? 'Sort unspawn notes' : '生成前排序音符';
			case 'opt_sort_spawn_desc':
				en ? 'ON: sort pending notes every frame before spawning (WARNING: extra cost at huge note counts). OFF: trust chart order.'
				   : '开：每帧生成前对未生成的音符排序（物量极大时是额外开销）。关：直接信任谱面原有顺序。';
			case 'opt_nps':              en ? 'Show & compute NPS' : '显示并计算 NPS';
			case 'opt_nps_desc':
				en ? 'OFF: NPS is neither computed nor shown (HUD and score line drop the NPS part). ON: normal.'
				   : '关：完全不统计 NPS 也不显示（HUD 与成绩行都去掉 NPS 段）。开：正常显示并统计。';
			case 'opt_hud_batch':        en ? 'HUD note counting speed' : '物量统计速度';
			case 'opt_hud_batch_desc':
				en ? 'How many notes the HUD counts per frame when working out the total. Higher = the totals appear sooner, but each frame costs a little more. Range 50,000 - 500,000,000.'
				   : '左侧 HUD 统计总物量时，每帧扫多少颗。调高能更快出总数，代价是每帧多一点开销。范围 5 万 - 5 亿（颗/帧）。';
			case 'opt_multik':           en ? 'MULTI-K MODE (stage 1)' : '多 K 模式（第一阶段）';
			case 'opt_multik_desc':
				en ? 'ON: read the chart by its own key count (keyCount / mania), draw that many columns per side, size every arrow at 4/n of normal so n columns fill exactly the old 4-column width (n<4 keeps normal size), force the note skin to "chip" with no shaders, and read .json charts ONLY (HCC cache and super performance are switched off automatically). OFF: everything behaves exactly as before.'
				   : '开：按谱面自己的键数（keyCount / mania）建列，箭头大小为正常大小的 4/n，n 列刚好填满原来 4 列那段宽度（n<4 保持正常大小）；材质强制 chip 且不走着色器；只读 json 谱面（HCC 缓存与超级性能模式会自动关掉）。关：与之前完全一致。';
			case 'opt_multik_scheme':    en ? 'MULTI-K KEY LAYOUT' : '多 K 键位方案';
			case 'opt_multik_scheme_desc':
				en ? 'Key layout for multi-K charts with more than 4 columns (4 columns always keeps the vanilla keys). Default layout is A S D F SPACE J K L ; for 9K. Layouts are fixed for now: there is no rebinding screen for them yet.'
				   : '多 K 谱面超过 4 列时用的键位（4 列一律沿用原版键位）。默认方案 9K 是 A S D F 空格 J K L 分号。目前键位是固定的，还没有单独的重绑界面。';
			case 'opt_super':            en ? 'SUPER PERFORMANCE MODE' : '超级性能模式';
			case 'opt_super_desc':
				en ? 'No note objects judged: scores settle in bulk from the chart cache, arrows are pure visuals killed on the judgement line and limited by the note cap, spawned with the vanilla time window, characters keep still. Auto-perfect, hand play unusable. Requires a cached (.hcc) chart.'
				   : '不判真实音符：按时间轴批量结算，箭头只作视觉、过判定线即销毁、数量由最大渲染音符数截断，生成仍用原版时间窗（不再收紧地平线），角色不播动画。自动全 Perfect，手打不可用。必须走谱面缓存（.hcc）。';
			case 'opt_skip_trap':        en ? 'Skip MY trap notes' : '跳过我方陷阱箭头';
			case 'opt_skip_trap_desc':
				en ? 'ON: your own trap notes (matched by noteType name, list in trapNotes.txt next to the exe) are never judged nor counted - neither hit nor miss, and they are left out of your note total. Opponent-side notes are always all played and counted. OFF (default): everything behaves as vanilla.'
				   : '开：我方那些陷阱箭头（按 noteType 名字识别，清单在 exe 旁的 trapNotes.txt 里）既不判命中也不算失误，同时不计入我方物量，打满能到 100%。对手侧一律照打照算。关（默认）：完全按原版处理。';
			case 'opt_art_limit':        en ? 'Rating popup speed limit' : '判定艺术字限速';
			case 'opt_art_limit_desc':
				en ? 'ON: judgement/combo popups fire at most once per frame (i.e. capped at your FPS) in super perf mode. OFF: no limit, fires every frame anyway (costs more).'
				   : '开：判定图与连击字每帧最多弹一次，也就是最多每秒 FPS 次（超级性能模式下生效）。关：不限速，每帧都弹（性能开销更大）。';
			case 'opt_strum_fx':         en ? 'Arrow hit FX (super mode)' : '箭头打击特效（超级模式）';
			case 'opt_strum_fx_desc':
				en ? 'ON: vanilla behaviour, arrows play their confirm animation on hit; when NPS exceeds FPS it is treated as NPS = FPS (one play per frame). OFF: no arrow animation at all.'
				   : '开：与原生一致，命中时箭头播 confirm 动作并按原速回弹；NPS 超过帧率时按每帧一次处理（等价 NPS=FPS）。关：箭头完全不动，最省。';
			case 'opt_splash_fx':        en ? 'Note splashes' : '喷溅特效';
			case 'opt_splash_fx_desc':
				en ? 'ON: note splashes show on hit, on both your side and the opponent side. OFF: no splash at all in normal play.'
				   : '开：命中时出现喷溅特效，自己侧和对手侧都有。关：普通模式下完全没有喷溅。';
			case 'opt_sp_better_hold_splash': en ? 'Better hold splash' : '更好的长条特效';
			case 'opt_sp_better_hold_splash_desc':
				en ? 'ON (default): while you hold a long note, the splash keeps firing and follows the strum all the way to the tail, then plays its end burst - this is how JSE does it. Works in BOTH normal and Super Performance mode. OFF: back to the current behaviour, a long note only splashes once when its head is hit.'
				   : '开（默认）：按住长条期间喷溅会持续喷射、跟着箭头一路到最后，松手时再放一次收尾爆点 —— JSE 就是这个表现。普通模式和超级性能模式都通用。关：回到现在的样子，长条只在开头命中时喷一次。';
			case 'opt_sustain_alpha':    en ? 'Sustain Opacity' : '长条透明度';
			case 'opt_sustain_alpha_desc':
				en ? 'How transparent the sustain (hold) arrows are. Default 60%, same as vanilla. 100% makes the whole long note one solid bar.'
				   : '长条（hold）箭头的透明程度。默认 60%，与原版一致；调到 100% 就是一根实心长条。';
			case 'opt_sp_splash_fx':     en ? 'Note splashes (super mode)' : '喷溅特效（超级模式）';
			case 'opt_sp_splash_fx_desc':
				en ? 'ON: both sides show splashes at a fixed 105 BPM; when NPS exceeds FPS it is treated as NPS = FPS (at most one per lane per frame). OFF: no splash in super mode.'
				   : '开：双方都出喷溅，固定按 105 BPM 播放；NPS 超过帧率时按每帧每轨最多一次处理（等价 NPS=FPS）。关：超级模式不出喷溅。';
			case 'opt_char_anim':        en ? 'Character sing anim (super mode)' : '角色唱歌动画（超级模式）';
			case 'opt_char_anim_desc':
				en ? 'ON: characters sing along with hitting lanes, same as vanilla; when NPS exceeds FPS it is treated as NPS = FPS (one sing per frame). OFF: no singing at all, cheapest.'
				   : '开：角色跟着命中轨道播唱歌动作，与原版一致；NPS 超过帧率时按每帧一次处理（等价 NPS=FPS）。关：完全不播，最省。';
			case 'opt_stage_json':       en ? 'Read stage from chart JSON' : '从谱面读取舞台';
			case 'opt_stage_json_desc':
				en ? 'Only matters when using .hcc cache. ON: load stage/background from the chart JSON as usual. OFF: skip it and use the default stage (faster load, less memory).'
				   : '只在用 .hcc 缓存时生效。开：照常从谱面 JSON 读舞台与背景图。关：不读，直接用默认舞台（加载更快、省内存）。';
			case 'pause_deaths':          en ? 'Blueballed: ' : '死亡次数：';
			case 'pause_practice':        en ? 'PRACTICE MODE' : '练习模式';
			case 'pause_charting':        en ? 'CHARTING MODE' : '编辑模式';
			case 'pause_load_error':      en ? 'ERROR WHILE LOADING CHART:' : '谱面加载失败：';
			case 'opt_note_no_shader':   en ? 'Shaderless: arrows / hit FX / splashes' : '无着色器渲染（箭头/打击特效/喷溅）';
			case 'opt_note_no_shader_desc':
				en ? 'ON: arrows, strum hit FX and note splashes all skip their RGB recolour shader and use the colours baked into their atlases. Everything then shares one texture state and batches together - draw calls drop from thousands to dozens in dense sections. Note skins that rely on the shader to colour a grayscale atlas will look washed out. OFF (default): recoloured by shader as usual.'
				   : '开：箭头、判定按钮的打击特效、喷溅特效三层一起不走 RGB 染色着色器，直接用各自图集里本来就有的颜色。三层共用贴图状态、能合批，密集段的绘制调用从几千次降到几十次。代价是靠着色器给灰度图上色的自定义皮肤会变淡。关（默认）：照常由着色器染色。';
			case 'opt_combo_opp':        en ? 'Combo counts opponent notes' : '连击含对手物量';
			case 'opt_nps_panel':       en ? 'NPS panel above health bar (3 lines)' : '血条上方 NPS 统计面板（三行）';
			case 'opt_nps_panel_desc':
				en ? 'ON: draws three numbers centred right above the health bar - line 1 opponent NPS, line 2 your NPS, line 3 the sum (each as current/max). Off (default): hidden.'
				   : '开：在血条正上方居中显示三行数字——第一行对手 NPS、第二行我方 NPS、第三行两者相加（每行均为 当前/最大）。关（默认）：不显示。';
			case 'opt_render_stats':    en ? 'Rendered/Skipped line above health bar' : '血条上方 Rendered/Skipped 统计行';
			case 'opt_render_stats_desc':
				en ? 'ON: draws a fourth line "Rendered/Skipped: current rendered/current skipped/max rendered/max skipped" just under the NPS panel, still above the health bar. Independent from the NPS panel switch. Off (default): hidden.'
				   : '开：在 NPS 面板下方（仍在血条上方）显示第四行「Rendered/Skipped: 当前渲染/当前跳过/最大渲染/最大跳过」。与 NPS 面板开关互相独立。关（默认）：不显示。';
			case 'opt_combo_opp_desc':
				en ? 'ON (auto-play only): combo counts your notes + opponent notes, and opponent-only moments pop the combo number without a rating icon. OFF: vanilla behaviour (combo = your notes only). Hand play is never affected.'
				   : '开（仅自动播放生效）：连击数 = 自己物量 + 对方物量，对手侧只弹连击数字、不弹评级图标。关：原版口径（连击只算自己的音符）。手打永远不受影响。';
			case 'gs_title':             en ? 'Gameplay Settings' : '游戏设置';
			case 'gs_perfect_window':    en ? 'Perfect Hit Window' : 'Perfect 判定窗口';
			case 'gs_perfect_window_desc':
				en ? 'Changes the amount of time you have for hitting a "Perfect" in milliseconds. Keep it below Sick or Sick becomes unreachable.'
				   : '以毫秒为单位调整 Perfect 判定的时间窗口。必须小于 Sick 窗口，否则 Sick 打不出来。';
			case 'gs_rating_popup':      en ? 'Rating Popup' : '判定弹图';
			case 'gs_rating_popup_desc': en ? 'Toggle the rating popup ("PERFECT" etc). On = show, Off = hide.' : '判定评级弹图开关。开 = 显示，关 = 隐藏。';
			case 'gs_combo_text':        en ? 'Combo Text' : '连击文字';
			case 'gs_combo_text_desc':   en ? 'Toggle the combo art and the combo number. On = show, Off = hide.' : '连击美术字与连击数字开关。开 = 显示，关 = 隐藏。';
			case 'gs_all_notes':         en ? 'All Notes' : '全部音符';
			case 'gs_all_notes_desc':    en ? 'Toggle drawing all notes (arrows). On = show, Off = hide everything.' : '所有音符（箭头）的绘制开关。开 = 显示，关 = 全部隐藏。';
			case 'cn_hint':              en ? 'Enter = confirm    Esc / Back = cancel' : 'Enter 确认   Esc / 返回 取消';
			case 'cn_save_title':        en ? 'Save as new profile (current: ' : '保存为新档案（当前 ';
			case 'cn_rename_title':      en ? 'Rename profile ' : '重命名档案 ';
			case 'opt_gc_collect':       en ? 'Force GC now' : '立即回收一次';
			case 'opt_gc_collect_desc':  en ? 'Run a full collection immediately (debug).' : '立刻做一次完整回收（调试用）。';
			case 'mob_title':            en ? 'Mobile Options' : '手机设置';
			case 'mob_enable':           en ? 'Touch controls' : '触屏控件';
			case 'mob_enable_desc':
				en ? 'Show the virtual pad on screen. Useful on touch laptops and tablets; the keyboard still works.'
				   : '在屏幕上显示虚拟按键。触屏笔记本/平板可用；键盘照常生效。';
			case 'mob_mode':             en ? 'Pad layout' : '按键布局';
			case 'mob_mode_desc':
				en ? 'RIGHT_FULL: arrows right, actions left. LEFT_FULL: mirrored. HITBOX: four hit zones. CUSTOM: saved positions.'
				   : 'RIGHT_FULL：方向右、动作左。LEFT_FULL：左右互换。HITBOX：判定线上四个命中区。CUSTOM：你保存的位置。';
			case 'mob_alpha':            en ? 'Pad opacity' : '按键透明度';
			case 'mob_alpha_desc':
				en ? 'How solid the virtual pad is drawn. Lower keeps more of the chart visible.'
				   : '虚拟按键的不透明程度。调低能多看到谱面。';
			case 'mob_hide_kb':          en ? 'Hide pad when typing' : '用键盘时隐藏按键';
			case 'mob_hide_kb_desc':
				en ? 'ON: any keyboard press hides the pad, a touch brings it back. OFF: always shows.'
				   : '开：一按键盘就隐藏虚拟按键，触摸叫回来。关：始终显示。';
			default: key;
		}
	}

	/** 直接用英文原文查表（设置菜单通用），查不到原样返回。 */
	public static function tr(src:String):String
	{
		if (src == null || src.length == 0 || isEn()) return src;
		var v:String = MAP.get(src);
		if (v != null) return v;
		// 兜底：描述里带换行/多空格，与表里的单空格 key 对不上
		var flat:String = src.split("\n").join(" ");
		v = MAP.get(flat);
		if (v != null) return v;
		var re = new EReg("[ \t]+", "g");
		flat = re.replace(flat, " ");
		v = MAP.get(flat);
		return v == null ? src : v;
	}

	/** 游戏内 HUD 行文案（NPS 保持英文以免占位）。 */
	public static function hud(key:String):String
	{
		var en:Bool = isEn();
		return switch (key)
		{
			case 'hits':      en ? 'Total Notes Hit: ' : '击中的Note: ';
			case 'opp_hits':  en ? 'Opponent Notes Hit: ' : '对手击中的Note: ';
			case 'combo':     en ? 'Max Combo: ' : '最大连击: ';
			case 'perfect':   en ? 'Perfects: ' : '完美: ';
			case 'sick':      en ? 'Sicks: ' : '很棒: ';
			case 'good':      en ? 'Goods: ' : '很好: ';
			case 'bad':       en ? 'Bads: ' : '不好: ';
			case 'shit':      en ? 'Shits: ' : '很差: ';
			case 'miss':      en ? 'Misses: ' : '失误: ';
			// v306：/Max 只加在底部成绩行（nps_seg），左侧详细栏恢复原标签
			case 'nps':       en ? 'NPS: ' : '每秒按键: ';
			case 'opp_nps':   en ? 'Opponent NPS: ' : '对手每秒按键: ';
			case 'score':     en ? 'Score: ' : '得分: ';
			case 'combo_cur': en ? ' | Combo: ' : ' | 连击: ';
			case 'counting':  en ? '/counting ' : '/统计中 ';
			case 'nps_seg':   en ? ' | NPS/Max: ' : ' | 每秒按键/最大: ';
			case 'notes':     en ? ' | Notes: ' : ' | Note总合: ';
			case 'miss_cur':  en ? ' | Misses: ' : ' | 失误: ';
			case 'rating':    en ? ' | Rating: ' : ' | 评级: ';
			case 'render_skip': en ? 'Rendered/Skipped: ' : '渲染/跳过: ';
			case 'clear':     'Clear'; // 结算标签一律英文（Clear / FC / SFC / GFC / PP / SDCB）
			default: key;
		}
	}

	/** v239：暂停界面菜单项。数组里存的仍然是英文（那是判定用的 key，不能动），
	 *  这里只负责「显示成什么」。英文语言原样返回。 */
	public static function pauseLabel(s:String):String
	{
		if (isEn()) return s;
		return switch (s)
		{
			case 'Resume':                '继续';
			case 'Restart Song':          '重新开始';
			case 'Change Difficulty':     '切换难度';
			case 'Options':               '设置';
			case 'Exit to menu':          '退出到菜单';
			case 'Leave Charting Mode':   '退出编辑模式';
			case 'Skip Time':             '跳转时间';
			case 'End Song':              '直接结束';
			case 'Toggle Practice Mode':  '练习模式开关';
			case 'Toggle Botplay':        '自动演奏开关';
			case 'BACK':                  '返回';
			default:                      diffName(s);   // 难度名（Easy/Normal/Hard）在这里一起翻译
		};
	}

	public static function diffName(n:String):String
	{
		if (isEn()) return n.toUpperCase();
		return switch (n.toLowerCase())
		{
			case 'easy': '简单';
			case 'normal': '普通';
			case 'hard': '困难';
			default: n;
		}
	}
}
