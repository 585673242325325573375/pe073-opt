# v175 — 渲染模式的英文名改为 Rendering mode

## 改动

- 主设置菜单里的条目名：`Renderer` → **`Rendering mode`**
- 子页面标题同步改为 `Rendering mode`
- `Lang` 词条键从 `"Renderer"` 改为 `"Rendering mode"`，中文名仍是「渲染模式」

这是一次纯改名，功能与字段都不变。

## 改动文件

- `patches/OptionsState.hx.patch`
- `add/options/RenderSettingsSubState.hx`
- `add/backend/Lang.hx`

## 状态

仅源码，未编译。
