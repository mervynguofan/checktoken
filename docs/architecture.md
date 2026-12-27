# CheckToken 跨平台架构调研与演进方案

调研日期：2026-12-26  
工程目录：`check_token/`  
当前状态：SwiftUI macOS 工程已有实现；Android 原生工程已建立并可编译；Windows 工程仍待实现。

## 1. 当前工程盘点

现有目录包含 SwiftUI macOS 主应用、WidgetKit 扩展、Swift core、MiniMax/MiMo/DeepSeek adapters、Keychain、JSON 本地存储、定时刷新、图表、Sparkle 更新脚本和 GitHub Actions；新增 `android/` 原生工程已包含 Compose UI、Provider 查询、Android Keystore 凭据加密、WorkManager 和 App Widget。

| 当前模块 | 当前职责 | 跨平台判断 |
| --- | --- | --- |
| `App/` | SwiftUI 页面、AppModel、设置和刷新入口 | 保留为 macOS UI；按新 UI spec 调整总览与导航 |
| `Sources/CheckTokenCore/Models.swift` | Provider/账号/指标/设置/Widget 数据模型 | 需要扩展单位、统计 scope、新鲜度、能力声明、原始周期等字段 |
| `*Adapter.swift`、`ProviderClient.swift` | Swift 网络传输和各平台字段映射 | 可复用到 macOS；Windows/Android 根据同一 API contract 独立实现并共享脱敏 fixtures |
| `KeychainStore.swift` | macOS 凭证保存 | macOS 继续使用；Windows 使用当前用户 DPAPI，Android 使用 Keystore 保护本地密钥 |
| `LocalStore.swift`、`RefreshCoordinator.swift` | 本地快照、历史和刷新 | 业务语义复用；各端实现本地持久化和系统调度适配 |
| `Widget/` | WidgetKit 时间线与 App Group 快照 | 只适用于 Apple 平台；Windows、Android 分别实现系统 provider/widget |
| `project.yml`/XcodeGen、Sparkle、release 脚本 | Xcode 工程构建、macOS 更新 | 保留在 macOS 子工程；Windows/MSIX、Android Gradle/AAB 各有独立构建链 |

工程现有文件在 Git 状态中均为未跟踪（`??`）；开始结构迁移前应检查仓库根与 ignore 规则，确保不是把本来已存在的用户文件误纳入版本控制。当前工程是 Mac 单端底座，不是现成的跨平台应用。

## 1.1 用户本机开发环境约定

- **Android 调试**：在 macOS 本机 Android Studio 中打开 `android/` Gradle 工程，使用 Android Emulator 或 USB 真机运行/断点调试。环境盘点发现 Android Studio.app、Android SDK、platform-tools、build-tools 和 Java 21 已安装；当前 `adb devices -l` 没有连接设备。现有 SDK 列出 Android 31、32、36、37 平台和 Android 37 emulator image。正式开始实现时由 Android Studio 的 SDK Manager 选择工程锁定的 compile/target SDK，并验证 emulator image 可启动。
- **Windows 调试**：在本机 Parallels Desktop 的 Windows 11 VM 内运行 Visual Studio/Windows App SDK 工具链并调试 Windows 工程。`prlctl list -a` 确认 VM“Windows 11”已存在，当前为 stopped。不会将 Windows 构建/调试假定为 macOS 端完成。
- **源码位置**：以 Git 仓库为唯一来源。可在 Windows VM 中从 Git checkout 构建；若采用 Parallels Shared Folders 映射当前目录，需先验证 MSBuild、文件监听、符号链接和构建速度，再决定是否作为日常方案。Android 工程仍直接使用本机工作区。
- GitHub Actions 对各端执行非交互构建与测试，签名密钥只注入发布流水线；交互式 UI/真机验证留在 Android Studio 和 Windows VM。
- Android Studio 2026.2 已打开 `android/` 工程；`./gradlew :app:assembleDebug` 已通过。手机为 vivo X100s Pro，adb 枚举为 `device`；首轮 APK 安装返回 `INSTALL_FAILED_ABORTED: User rejected permissions`，需要在手机端允许通过 USB 安装后才能完成运行期视觉和 logcat 验证。

## 2. 推荐总体架构

选择三端原生壳 + 共享协议规范：

1. **Provider Contract**：版本化 JSON/Markdown 契约，定义能力、指标单位、账号范围、周期和错误语义。
2. **Adapter**：每端对同一官方接口做网络请求与解析。Provider 能力低且 API 简单，先让各端代码独立，靠 fixture 和契约测试保证结果一致。
3. **Domain**：统一 `ProviderAccount`、`Metric`、`UsagePoint`、`RefreshState`、`Capability` 模型。数据模型语义一致，平台持久化实体可以不同。
4. **Platform services**：各端独立提供 credential vault、数据库、后台 scheduler、Widget bridge、通知和 deep link。
5. **UI**：SwiftUI、WinUI 3、Jetpack Compose 分别实现，遵守 `docs/platform-ui-spec.md`。

不建议将当前 Swift core 直接迁移到某跨端 UI 框架：Widget、后台调度、Keychain/Keystore、签名分发均是平台能力，现有逻辑并不跨三端可编译。先用三端原生实现获得系统体验和独立发布能力；若后续 adapter 重复维护成本高，再评估 Kotlin Multiplatform 纯网络/解析层，但不把它作为 UI 或 credential storage 的统一层。

## 3. 数据与能力边界

建议核心模型：

- `ProviderDescriptor`: provider id、可选凭证类型、地区、支持能力和接口版本。
- `MonitoredAccount`: id、provider、alias、credentialRef、region、启用状态、配置时间。
- `Metric`: kind、decimal value、unit、scope、model/project、period start/end、resetAt、source、confidence、fetchedAt。
- `AccountSnapshot`: 每账号最后成功 metrics、最后尝试、错误类别、freshness deadline。
- `UsagePoint`: metric kind、时间 bucket、值、bucket duration、timezone/source。
- `RefreshPolicy`: enabled、period、backgroundEnabled、per-provider backoff。

模型不能以 `Double` 代替所有货币/积分单位的语义；数量要保存单位和精度。`resetAt` 与统计周期是可选字段。聚合器必须先验证同单位、同周期、互不重叠的 scope，再决定是否汇总。

## 4. 凭据和数据存储

- macOS：Keychain 保存 secret；应用数据存 Application Support；Widget 通过 App Group 读取不含密钥的展示快照。
- Windows：API Key 使用当前 Windows 用户上下文的 DPAPI（`CryptProtectData`，不启用 machine scope）加密后保存在 LocalAppData；避免使用可能随 Microsoft 账户漫游的 Credential Locker。非敏感账号/历史保存在 SQLite；widget 只读脱敏数据。
- Android：Room 保存账号/历史等非秘密数据；Android Keystore 保护数据库加密密钥或加密 credential blob。Keystore key 不导出，硬件支持情况按设备查询。
- HTTP 请求不得将 Key 写入 URL、日志和 crash report。错误诊断记录 provider、状态码、请求时间、脱敏 trace id。
- 本地优先，无同步服务。三端配置彼此独立，迁移可先支持显式脱敏导出；任何含 Key 的导入导出需额外安全设计。

## 5. 后台刷新调度

| 平台 | 首选方案 | 系统边界 |
| --- | --- | --- |
| macOS | 用户启用后注册 `SMAppService.agent`/LaunchAgent；前台由应用协调刷新 | 受登录、睡眠、关机和网络状态影响；WidgetKit 只读快照，timeline 由系统刷新 |
| Windows | 打包应用 startup task + 用户态 scheduler；根据用户配置唤醒/刷新 | Widgets Board provider 唤起由宿主控制；睡眠、关机、策略和资源限制会延后 |
| Android | WorkManager unique periodic work；前台手动刷新使用 coroutine | 周期工作最短 15 分钟且不精确；Doze、电池优化、厂商策略可延迟；不使用高频闹钟绕过省电 |

服务端 429 与网络错误走指数退避；认证错误暂停该账号并提示用户；其他账号继续刷新。下一次运行时间只是计划时间，不作为保证。

## 6. Widget/小组件数据通道

主应用/后台任务完成查询后，将指标映射为脱敏 widget DTO 并写本地存储。Widget 绝不读 credential store。点击卡片 deep link 打开对应账号。

- macOS：App Group JSON/SQLite snapshot + WidgetKit TimelineProvider。
- Windows：MSIX 注册 Widget Provider，Adaptive Card 更新基于同一份脱敏本地 snapshot。
- Android：AppWidgetProvider/RemoteViews，更新使用 AppWidgetManager；根据数据刷新触发更新，系统周期策略仅用作兜底。

## 7. 工程目录目标

建议在当前工程根下逐步整理，不一次性搬迁导致 Xcode 工程失效：

```text
check_token/
  README.md
  docs/
    requirements-draft.md
    architecture.md
    platform-ui-spec.md
    provider-contract.md
  macos/
    CheckToken.xcodeproj/
    App/
    Sources/CheckTokenCore/
    Widget/
    scripts/
  windows/
    CheckToken.sln
    src/CheckToken.App/
    src/CheckToken.WidgetProvider/
    packaging/
  android/
    settings.gradle.kts
    app/
    core/
    widget/
  contracts/
    providers/
    fixtures/
  .github/workflows/
    macos.yml
    windows.yml
    android.yml
```

先补文档和目录规划，再逐端迁移。当前根目录 XcodeGen 相对路径依赖较多；迁到 `macos/` 时必须同步调整 project.yml、Config、脚本和 CI，而不是仅移动文件。

## 8. CI / 分发建议

- macOS runner：`swift test`、Universal 2 archive、签名、公证与 notarization ticket 验证、DMG/更新包。
- Windows runner：dotnet build/test、MSIX 打包与签名检查、Widget manifest 验证。
- Android runner：Gradle lint/test、APK/AAB 产物、签名 secret 仅在发布 job 注入。
- PR CI 使用 fake transport + 脱敏 fixture；不得在 CI 调真实用户 Key。
- 各端自动更新走独立机制：macOS Sparkle/HTTPS feed；Windows MSIX Store/包更新机制；Android Play 更新或应用内更新。不得把 macOS Sparkle 方案照搬到其他平台。

## 9. 关键风险和待验证项

1. MiniMax M Plan 文档给了查询 URL 和重置窗口，但工程当前适配器需要以真实脱敏响应和最新官方 schema 再验证字段映射。
2. Windows Widgets provider 正式支持 Windows 11 Widgets Board 且需要打包注册；MSIX 发布和签名是小组件可发现的重要依赖。
3. Android 的后台时间点不确定，UI 与用户说明不能承诺精确 15 分钟抓取。
4. 跨设备同步不在首版范围；用户必须分别添加密钥。
5. 三端同一账号查询可能重叠或平台侧账号级返回，统计必须默认不做跨账号无条件合计。
6. 现机器是否具备 Windows/Android build toolchains、完整 Xcode 与签名条件尚需环境盘点；不能据此宣称三端已成功编译。

## 10. 官方资料

- MiniMax M Plan：<https://platform.minimax.io/docs/m-plan/faq>
- MiMo 余额/Token Plan/日用量：见需求稿官方资料列表。
- DeepSeek 余额：<https://api-docs.deepseek.com/zh-cn/api/get-user-balance/>
- Microsoft Windows Widgets：<https://learn.microsoft.com/windows/apps/develop/widgets>
- Microsoft Widget providers：<https://learn.microsoft.com/en-us/windows/apps/develop/widgets/widget-providers>
- Microsoft Widget provider manifest：<https://learn.microsoft.com/en-us/windows/apps/develop/widgets/widget-provider-manifest>
- Microsoft Credential Locker（注意其可能随 Microsoft 账户漫游，本产品不采用此模式）：<https://learn.microsoft.com/en-us/windows/apps/develop/security/credential-locker>
- Microsoft DPAPI `CryptProtectData`：<https://learn.microsoft.com/en-us/windows/win32/api/dpapi/nf-dpapi-cryptprotectdata>
- Android WorkManager 定期任务：<https://developer.android.com/develop/background-work/background-tasks/persistent/getting-started/define-work>
- Android App Widgets：<https://developer.android.com/develop/ui/views/appwidgets>
- Android Keystore：<https://developer.android.com/privacy-and-security/keystore>
- Apple WidgetKit：<https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date>
- Apple SMAppService：<https://developer.apple.com/documentation/servicemanagement/smappservice>
