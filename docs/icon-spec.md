# CheckToken 应用图标规范

图标母版与渲染脚本：`scripts/render-icons.swift`，可重复执行重新生成全部资源。矢量母版：`design/assets/checktoken-mark.svg`。

## 视觉结构

- 底板：深海军蓝渐变（`#16283B → #080E18`），macOS/Windows 用苹果式超椭圆（squircle，n = 5）。
- 主图形：青绿闪电（`#59F0D4`），表达“用量/额度”。
- 辅助图形：额度刻度环（半透明青绿）+ 虚线内环 + 琥珀刻度点，表示周期与重置事件。

## 各平台尺寸与选取规则

系统不会在运行时缩放同一张图，而是按平台规范挑选资源槽位；我们必须把每个槽位都备齐。

### macOS

| 用途 | 像素 | 提供方式 |
|---|---|---|
| AppIcon.appiconset | 16/32/128/256/512（各含 1x 与 2x，共 10 张） | `App/Assets.xcassets/AppIcon.appiconset` |
| 最大图标 | 1024（512@2x） | 同上，编译进 Assets.car |
| Dock / Finder / 启动台 | 复用上述 128–1024 | macOS 26 起可进一步迁移到 Icon Composer（`.icon`） |

Apple 的图标网格要求底板只占画布约 82%，四周留白。我们之前的图标铺满 1024 画布，视觉上比其他 App 大一圈；现在底板统一按 0.82 渲染，尺寸观感与系统图标一致。

### iOS / iPadOS

| 用途 | 像素 | 说明 |
|---|---|---|
| App Store / 主屏图标 | 1024×1024 单张 | 满幅无透明、无圆角，系统套 squircle 遮罩 |
| Spotlight / 设置 / 通知 | 由 1024 缩放 | Xcode 自动派生 120/80/60/40 等尺寸 |
| iPad / CarPlay / 快捷指令 | 同源 1024 | 同一张通用图 |

`iOS/Assets.xcassets/AppIcon.appiconset` 只保留一张 1024 通用图即可，其余由 Xcode 生成。

### Android

| 形式 | 尺寸 | 说明 |
|---|---|---|
| 自适应图标前景 | 108dp 画布（mdpi 108 / hdpi 162 / xhdpi 216 / xxhdpi 324 / xxxhdpi 432 px） | 图形必须落在中央 72dp 安全区内，我们按 0.58 画布比例绘制 |
| 自适应图标背景 | 同上 | 满幅渐变，系统按遮罩裁切 |
| 单色层（主题图标） | 同上 | Android 13+ 主题图标使用，仅闪电剪影 |
| 旧版启动图 | mdpi 48 / hdpi 72 / xhdpi 96 / xxhdpi 144 / xxxhdpi 192 | API 26 以下系统直接显示整图 |

资源位置：`android/app/src/main/res/drawable-<density>/ic_launcher_{foreground,background,monochrome}.png` 与 `mipmap-<density>/ic_launcher{,_round}.png`。

### Windows

| 用途 | 尺寸 |
|---|---|
| `.ico` | 16 / 24 / 32 / 48 / 64 / 128 / 256（256 以 PNG 形式内嵌） |
| 窗口与任务栏 | 复用 `.ico`，系统按 DPI 选取 |

Windows 不做圆角遮罩，因此底板按 0.88 留边，避免和其他应用图标相比显得过大。

## 规则

- 一个平台只提供一套图形语言，差异仅体现在画布留白、遮罩和形状上。
- 图形不依赖颜色单独表达状态；深色背景下文字与进度条保持足够对比度。
- 重新生成图标后必须分别构建四端，确保资源被正确打包（actool / aapt / MSBuild 会校验槽位完整性）。
