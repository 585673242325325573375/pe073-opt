# v216 — 重置歌曲 / 进设置返回 / 编辑器退出后加载不到谱面

## 根因
`Song.loadFromJson()` 开头有一段 v196 加的无条件清理：

```haxe
ChartCache.stubJson = '';
ChartCache.stubFolder = '';
```

它的本意是修「关掉 hcc 后换歌，结果放的还是上一首」。但副作用是：只要有任何一次载谱（包括加载 `events`），
「上次是哪个 json 的缓存」这条线就被抹掉了。之后：

- **重置歌曲** → `destroy` 清表 → `create` 想重挂，但 `stubJson` 已经是空串 → 没有东西可挂 → 只剩音乐和倒计时；
- **暂停进设置再回来** → 同上；
- **编辑器退出** → 编辑器期间表也清了，`stubJson` 又空 → 掉回完整 json，大谱面直接加载不出来。

## 修法
把「无条件作废」改成「只有真的换成另一首谱面才作废」：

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
		ChartCache.editorRestore = false;
	}
}
```

- 同一首（重置 / 设置返回 / 编辑器回来 / create 自己重挂）→ 保留 stub，能重新挂缓存；
- 换成另一首 → 作废 stub 和编辑器标记，绝不会把上一首塞回来；
- 加载 `events` → 完全不动 stub（以前这里就是偷偷把线掐断的元凶之一）。

另外把编辑器标记从 `PlayState` 挪到 `ChartCache.editorRestore`（静态，`clear()` 不清），
这样 `Song` 里换歌判断可以直接把它一起清掉，不用反向依赖 `PlayState`。

只出源码，不出编译包。
