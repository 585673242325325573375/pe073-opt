# v236 — 212 底座上的无着色器渲染（自包含）+ 234 的主界面改名

这条线**从 v212 那个 commit 拉出来的独立分支**（`src/212-236`），不是主线往后走。
主线已经到 v235，用的是 v224 引入的那套 `noteNoShader`；这里重写一份**不引用 224 以后任何东西**的实现，
所以它能直接套在 212 的底座上。

## 一、236：无着色器渲染（箭头 / 打击特效 / 喷溅）
开关位置：视觉与界面 → **Note Splash Opacity 下面、喷溅特效上面**（跟 224 那个位置一致），
键名 `noteNoShader`，默认关，存档跟其它设置一起走。

三层分别怎么关：

1. **箭头本体**（`Note.spApplyNoShader`）
   构造末尾、`defaultRGB()`、`set_noteType()` 改色之后各关一次。
   `set_r/g/b` 里带 `cloneOriginal()`，每次灌通道参数都会把 shader 装回去，不补就白关。
2. **打击特效 / 判定按钮**（`StrumNote.spApplyNoShader`）
   `playAnim()` 里先看总开关，开了直接停用，不再按 confirm / static 分别判断；
   `reloadNote()` 换皮重载之后也补一次。
3. **喷溅**（`NoteSplash.spApplyNoShader`）
   构造时设一次，**`setupNoteSplash()` 每次复用再设一次**。
   喷溅是池化复用的，只在构造时设的话，开关改动后池里的老实例还挂着染色 shader，等于没关。

三个文件都是拿 **0.7.3 原版**改的，没有 213～235 那些长条 confirm、吞箭头改动的任何痕迹。

## 二、234：主界面加一行、启动 intro 改名
- 主界面左下角最上面加一行 `Singularity Engine v0.0.0`，原来的 `Psych Engine v0.7.3` 一个字没动，
  三行字体/描边/间距一致；
- 进主菜单之前那段滚动字幕 `Psych Engine by` → `Singularity Engine by`，作者署名不动。

## 三、这条线的边界
- 分支 `src/212-236`，**不能合并回主线**（主线 v235 用了同名字段和同一套实现，会冲突）；
- 之后要么在这条线上继续，要么主线继续，两条分开；
- 分支名不是 `build/**`，所以 push 不会触发云端构建，只出源码。

只出源码，不出编译包。
