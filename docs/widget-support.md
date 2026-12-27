# 小组件与后台刷新支持矩阵

调研日期：2026-12-26。小组件只读取脱敏快照，不保存 API Key，也不直接请求平台接口。

| 平台 | 当前工程状态 | 可显示内容 | 后台刷新方式与限制 |
| --- | --- | --- | --- |
| Android 手机/平板 | 已有 `AppWidgetProvider`、配置 Activity、2x2/4x2 RemoteViews | 全部账号或指定账号的余额、套餐余量、重置倒计时、更新时间 | WorkManager 刷新主应用数据，完成后主动更新 widget；系统省电、厂商策略和 Doze 会延迟，不能保证准点 |
| macOS 14+ | 已有 WidgetKit extension、App Group、AppIntent 账号选择 | 小/中/大尺寸账号摘要、余额、套餐余量、状态与更新时间 | WidgetKit `Timeline` 建议 15 分钟后更新；时间线由系统调度，睡眠和系统策略会延迟 |
| iPhone/iPad iOS | 当前仓库没有 iOS Application/Widget Extension target | 不能声称已支持 iOS 小组件 | 需要单独 iOS target、共享 App Group、iOS 版 Keychain/刷新任务和 WidgetKit target；macOS widget 代码不能直接当作 iOS 发布产物 |
| Windows 11 | 只有主窗口指标卡，Widgets Board provider 尚未完成 MSIX 注册 | 目前不提供可添加 Windows Widget | 需要 MSIX、Widget provider manifest 和打包注册后再验证 |

## 使用方式

- Android：安装最新 APK 后，在桌面长按 → 小组件 → CheckToken，选择“全部账号”或单账号。
- macOS：通知中心/桌面编辑小组件 → 添加“Token 监控” → 可选账号。
- 小组件显示的是最近一次成功快照。它不会因为自己被放在桌面上就绕过系统后台限制；真正的查询由主应用的后台任务完成。

## 后续 iOS 工作项

1. 在 Xcode 工程增加 iOS App target 与 iOS Widget Extension target。
2. 将 CheckTokenCore 的网络适配和存储抽取到 iOS 可用的共享 target。
3. 使用 App Group 共享脱敏快照，API Key 继续放在 iOS Keychain。
4. 采用 BGTaskScheduler/系统刷新策略，并在界面上明确“尽力刷新”。
5. 在真实 iPhone 上测试添加、删除、锁屏、低电量和网络切换。

## iOS target added (2026-12-26)

- `CheckTokeniOS` is an iOS/iPadOS SwiftUI target (deployment target iOS 17).
- `CheckTokeniOSWidget` is a WidgetKit extension with small, medium and large families. It reads the shared display-only snapshot and does not query providers itself.
- Background refresh must use iOS system scheduling (BGTaskScheduler/WidgetKit timelines); the current app offers foreground/manual refresh and a WidgetKit timeline request. iOS may defer both and does not guarantee the requested 15-minute cadence.
- Add-account UI lists the full provider catalog with search, credential-kind choice, account alias, API key field and official website link. Only MiniMax, MiMo and DeepSeek can currently pass the app's real provider adapter. OAuth login and all other provider adapters are explicitly pending.
- Simulator compilation succeeds. Simulator installation is currently blocked by iOS Simulator rejecting the embedded WidgetKit extension placeholder (`Invalid placeholder attributes`); a signed physical-device install has not been verified. App Group provisioning also requires the developer account's matching App Group entitlement before sharing data between app and widget on device.


## macOS 小组件验证（2026-12-26）

macOS 端使用 WidgetKit 小组件扩展 `CheckTokenWidget`，已随应用嵌入 `CheckToken.app/Contents/PlugIns/CheckTokenWidget.appex`。

功能范围：小/中/大三种尺寸；支持通过 `AccountSelectionIntent` 选择要展示的账号，不选择时展示多个账号；读取共享容器中的 `widget.json`（仅展示数据，不含凭证）；显示平台名、别名、剩余量、错误标记与重置倒计时；点击可跳回应用。

本地验证结果：

- 未签名的包会让系统忽略该插件（`pluginkit` 查不到扩展），桌面无法添加小组件。
- 手工 ad-hoc 签名时如果开启 hardened runtime，内嵌 `CheckTokenCore.framework` 会因库校验报 “different Team IDs” 而启动崩溃。
- 正确做法：`scripts/sign-local.sh` 按「框架 → 小组件扩展 → 主程序」顺序 ad-hoc 签名，不启用 hardened runtime，并展开 `$(APP_GROUP_ID)`；随后 `codesign --verify --deep --strict` 通过。
- 签名后 `pluginkit -m -p com.apple.widgetkit-extension` 能列出 `com.guofan.checktoken.widget`；应用正常启动；共享容器 `~/Library/Group Containers/group.com.guofan.checktoken/CheckToken/` 内生成 `monitor.json` 与 `widget.json`。
- 访问 App Group 会触发一次系统「访问其他 App 的数据」授权，出现在未签名版本上；ad-hoc 签名版本复测未再触发。用 Developer ID 正式签名后该提示不会出现。
- 桌面上添加小组件需要手动操作：桌面右键 → 编辑小组件 → 搜索 CheckToken → 添加。该步骤无法脚本化，尚未自动化验证。

正式分发时小组件扩展必须与主程序使用同一 Developer ID 证书，并且 App Group `group.com.guofan.checktoken` 已在开发者后台注册。
