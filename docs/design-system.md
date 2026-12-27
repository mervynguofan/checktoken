# CheckToken 跨平台视觉与响应式规范

## 品牌图形

- 主图形：青绿色闪电叠加额度刻度环，琥珀色刻度点表示阈值/重置事件。
- 主背景：深海军蓝渐变；品牌强调色 `#63E5D2`；辅助蓝 `#9EAFFF`；提醒 `#FFBF69`；错误 `#FF7E84`。
- 图形源文件：`design/assets/checktoken-mark.svg`。渲染母版与尺寸：`design/assets/checktoken-*.png`。
- Android 使用 adaptive icon（独立背景、透明前景）以及旧版密度图；Apple 使用 AppIcon asset catalog；Windows 使用多尺寸 PNG ICO。

## 产品界面结构

| 平台 | 导航 | 内容布局 | 添加订阅 | 密度和输入适配 |
|---|---|---|---|---|
| Android 手机（窗口宽度 < 840dp） | 底部三项导航 | 单列账号卡 | 全屏/大弹窗、搜索平台网格 | edge resize，纵向滚动，键盘自动缩放 |
| Android 折叠屏/平板（≥ 840dp） | 左侧 NavigationRail | 双列卡片；超宽窗口三列 | 宽窗双栏可读布局 | 折叠/展开按实际窗口宽度切换；旋转及分屏由系统重新布局 |
| iPhone | 原生 TabView | 手机单列；regular 宽度自适应多列 | NavigationStack Form + 搜索网格 | 动态类型、系统安全区、键盘避让 |
| iPad | 原生 TabView | LazyVGrid 自适应卡片 | 自适应平台卡片网格 | 横竖屏及分屏使用 horizontal size class |
| macOS | NavigationSplitView | 自适应账号卡、内容最大宽度 | 原生 sheet + Picker | 最小窗口下仍保持侧栏和表单可读，超宽页面留白 |
| Windows | 左侧工作区导航 | 滚动账号卡片 | 可调整窗口的原生 ComboBox 表单 | 支持 760px 起始窗口、缩放显示与滚动 |

## 组件和状态

- 所有账号卡明确显示平台、别名、凭证类型、最近刷新、错误或重置时间。
- 同类数据不跨币种求和；缺少平台字段时不绘制虚构数值。
- 只有确有历史采样数据时才绘制趋势。
- 交互目标至少 44pt（Apple）/48dp（Android）；重要动作使用品牌青绿，删除使用系统危险色。
- 深色背景下文字对比优先；信息层级使用标题、辅助说明、卡片边框和间距，不依赖颜色单独表达状态。

## 应用图标输出

- `design/assets/checktoken-mark.svg`：可编辑矢量母版。
- `App/Assets.xcassets/AppIcon.appiconset`：macOS 图标全尺寸集。
- `iOS/Assets.xcassets/AppIcon.appiconset`：iOS 1024×1024 无透明通用图标。
- Android `mipmap-*`：48、72、96、144、192px 旧式启动图；`mipmap-anydpi-v26` adaptive foreground/background。
- `windows/CheckToken.Windows/Assets/checktoken.ico`：16、32、64、128、256px ICO。

## Android 验证矩阵

- 编译覆盖 Compose 断点及资源引用。
- 设计断点：小型手机 360dp、常规手机 393dp、折叠屏窄态 600–839dp、展开态 840–1199dp、平板 1200–1499dp、宽屏 1500dp 以上。
- 真机/OEM 的 hinge 遮挡、自由窗尺寸和桌面网格仍须在相应实体设备验证；应用根据可用窗口宽度布局，不硬编码机型像素。
