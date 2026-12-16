# 长条按钮特效（可选模块，默认不存在）

从 v232 起，**长条（sustain 段）的按钮特效在源码里已经彻底不存在**：
普通模式、超性三档、双方侧，长条一律不点亮箭头、不播 confirm。
普通箭头（含长条头那一颗，它 `isSustainNote == false`）完全正常。

这个目录是一份「怎么重新加回来」的说明。**它不参与构建**，`workflow` 只跑 `patches/` 和 `add/`，放在这里不会进包、也不会影响编译。

---

## 加回来要动的五个点

全部在 `source/states/PlayState.hx`。

### 1. 命中入口 —— 我方（`goodNoteHit`，大约 5200 行）

现在是这样：

```haxe
		// v232：长条（sustain 段）不再点亮按钮；长条头那颗 isSustainNote 是 false，照旧播
		if (!note.isSustainNote)
		{
			if(!cpuControlled)
			{
				var spr = (oppLane ? opponentStrums : playerStrums).members[note.noteData];
				if(spr != null)
				{
					spr.playAnim('confirm', true);
					if (oppLane) spr.resetAnim = ART_CONFIRM_SEC / playbackRate;
				}
			}
			else strumPlayAnim(oppLane, Std.int(Math.abs(note.noteData)), ART_CONFIRM_SEC / playbackRate);
		}
```

加回来就把外层条件去掉（或改成 `if (true)` 保留结构）。

### 2. 命中入口 —— 对手（`opponentNoteHit`，大约 5125 行）

```haxe
		if (!note.isSustainNote)
			strumPlayAnim(!selfAutoN, Std.int(Math.abs(note.noteData)), ART_CONFIRM_SEC / playbackRate);
```

同样去掉外层条件。

### 3. 吞箭头（`swallowTick`，大约 1918 行）

```haxe
			if (!n.isSustainNote)
			{
				if (oppSide) maskO |= 1 << lane; else maskP |= 1 << lane;
			}
```

长条要能点亮按钮，就得让它也往掩码里写：去掉 `if (!n.isSustainNote)` 这层。

### 4. 按住期续期（`swallowTick` 帧末）

现在**没有**这段了（v232 删掉了）。要加回来就放在 `if (maskP == 0 && maskO == 0 && !holdLive) return;` **之前**：

```haxe
		for (l in 0...4)
		{
			if (songPos < spHoldP[l]) maskP |= 1 << l;
			if (songPos < spHoldO[l]) maskO |= 1 << l;
		}
```

### 5. 帧末播放（`spStrumSide`，大约 1560 行）

```haxe
				var holding:Bool = (base == 0) ? (Conductor.songPosition < spHoldP[i]) : (Conductor.songPosition < spHoldO[i]);
				if (!holding) spHoldStrum(spr, 0.15);
```

要恢复成「按住期间也一直亮」，把 `holding` 判断去掉即可 —— 但**别直接每帧 force 重播**，那会永远停在 confirm 第 0 帧，看着像没动。用 lua 那套：`playAnim('confirm', true)` + `resetAnim = 0.15`（`spHoldStrum` 就是这么实现的）。

---

## 加回来时的坑（都是踩过的）

- **`spHoldStrum()` 现在就还在**，普通箭头一直在用它，恢复时直接复用，别新写一份。
- **对手侧必须自己给 `resetAnim`**：对手箭头没有 `keyReleased` 帮忙复位，不给就会停在 confirm 最后一帧。
- **别把「只有长条按住、没有箭头命中」的帧提前 return 掉**：`maskP == 0 && maskO == 0` 时 `swallowTick` 会 `return`，角色动作靠的是后面那段 `holdLive` 判断，恢复时这段别删。
- 掩码里一旦有长条，`spLaneAge` 的冷却就会被长条一直顶着，普通箭头复位的时机要跟着一起看。
