# v237 — 用 v216 的修法补 212 底座的老毛病：重置 / 进设置 / 编辑器退出后加载不到谱面

## 先说结论：216 不能直接搬
216 的改动是三块：`Song.hx` 换歌判断、`ChartCache.editorRestore` 新静态、`PlayState` 里把
`editorStubRestore` 挪进 `ChartCache`。后两块依赖 v213 引入的「编辑器回来强制重挂」那一套，
212 底座上根本没这东西，硬 apply 会错位。所以这里只搬**真正治病的第三块之外的核心**：
`Song.loadFromJson()` 里那段判断，按 212 的上下文重写落位。

## 根因（212 上原样存在）
`Song.loadFromJson()` 开头有一段 v196 加的无条件清理：

```haxe
ChartCache.stubJson = '';
ChartCache.stubFolder = '';
```

本意是修「关掉 hcc 后换歌，放的还是上一首」。但副作用是：只要有任何一次载谱
（包括加载 `events`），「上次是哪个 json 的缓存」这条线就被抹掉。之后：

- **重置歌曲** → `destroy` 清表 → `create` 想重挂，`stubJson` 已经是空串 → 没东西可挂 → 只剩音乐和倒计时；
- **暂停进设置再回来** → 同上；
- **编辑器退出** → 编辑器期间表也被清，`stubJson` 又空 → 掉回完整 json，大谱面直接加载不出来。

## 修法
把「无条件作废」换成「只有真的换成另一首谱面才作废」：

```haxe
var stubFolderNow:String = (folder == null) ? '' : folder;
if (jsonInput != 'events')
{
	var sameSongAsStub:Bool = (ChartCache.stubJson.length > 0
		&& ChartCache.stubJson == jsonInput && ChartCache.stubFolder == stubFolderNow);
	if (!sameSongAsStub)
	{
		ChartCache.stubJson = '';
		ChartCache.stubFolder = '';
	}
}
```

- 同一首（重置 / 设置返回 / 编辑器回来 / create 自己重挂）→ 保留 stub，能重新挂上缓存；
- 换成另一首 → 照旧作废，绝不会把上一首塞回来（v196 要保的那个效果还在）；
- 加载 `events` → 完全不动 stub，这一条以前就是偷偷把线掐断的元凶之一。

212 没有 `editorStubRestore`，所以没搬 216 那半截搬迁工作；`PlayState` 那边的重挂分支保持原样。

只出源码，不出编译包。
