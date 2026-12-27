# CheckToken

多平台 AI 用量与额度监控工具。在同一界面里集中查看 MiniMax、小米 MiMo、DeepSeek 等平台的余额、套餐余量、用量曲线与重置倒计时，并支持通过桌面小组件在不开 App 的情况下查看。

同一套核心逻辑，四端原生实现：**macOS**（SwiftUI + WidgetKit）、**iOS/iPadOS**（SwiftUI + WidgetKit）、**Android**（Compose + AppWidget）、**Windows**（WPF）。

![跨平台界面示意](design/ui-visual-spec.svg)

## 特性

- **一个界面看全部平台**：多账号并列展示，单位不混算，不推算平台没有提供的数据。
- **完整平台目录**：内置 57 个平台与入口，覆盖官方 API、Token Plan、客户端登录与自建中转站；每项标注凭证类型、可查询的数据边界与接入状态。
- **定期刷新**：各端按可配置间隔自动更新，前台手动刷新随时可用；后台调度由操作系统决定，不承诺准点。
- **桌面小组件**：四端均支持，可按账号选择展示；小尺寸轮播单账号，中尺寸每行关键信息，大尺寸尽可能多展示账号明细。
- **凭证不出设备**：macOS/iOS 用 Keychain，Android 用 Keystore + AES-GCM，Windows 用 DPAPI；密钥不写入小组件快照、不进日志、不进仓库。
- **跨尺寸适配**：Android 按窗口宽度切换底部导航 / 侧边导航与卡片列数，适配折叠屏、平板与宽屏；iOS 使用 size class 自适应布局。

## 平台支持

| | macOS | iOS / iPadOS | Android | Windows |
|---|---|---|---|---|
| 界面 | SwiftUI | SwiftUI | Jetpack Compose | WPF |
| 最小系统 | macOS 14 | iOS 17 | Android 8.0 (API 26) | Windows 10 / 11 |
| 小组件 | WidgetKit（小/中/大） | WidgetKit（小/中/大） | AppWidget（可配置） | 计划中 |
| 后台刷新 | LaunchAgent | 系统调度 + 时间线 | WorkManager | 应用运行时定时器 |
| 本地存储 | App Group | App Group | 应用私有目录 + Keystore | DPAPI |
| 构建 | `scripts/build-local.sh` | `scripts/generate-project.sh` + xcodebuild | `android/gradlew :app:assembleDebug` | `dotnet publish` |

## 已接入的额度查询

| 平台 | 凭证 | 可获取的数据 |
|---|---|---|
| MiniMax | M Plan 专用 Key（区分国际区/中国区） | 模型窗口剩余比例、窗口状态、重置倒计时 |
| 小米 MiMo | `sk-` Key | 账户余额、按日用量 |
| 小米 MiMo | `tp-` Key | Token Plan 积分余量与周期 |
| DeepSeek | 普通 API Key | 账户余额 |

其余平台已完成目录、凭证类型与官网入口的整理，**尚未接入自动查询**——界面会明确标注状态，不会用估算值冒充平台数据。逐平台能力边界见 [docs/provider-catalog.md](docs/provider-catalog.md)。

## 工程结构

```text
App/                       macOS SwiftUI 主应用
Widget/                    macOS WidgetKit 小组件
iOS/ iOSWidget/            iOS 应用与小组件
Sources/CheckTokenCore/    平台适配器、Keychain、本地存储、刷新协调器（Apple 端共享）
Tests/CheckTokenCoreTests/ 解析与存储测试
android/                   Android 原生工程（Compose + AppWidget + WorkManager）
windows/CheckToken.Windows/ Windows WPF 工程
design/                    图标母版、渲染脚本与界面示意
Config/                    xcconfig 与 LaunchAgent 模板
scripts/                   工程生成、构建、打包、签名、图标渲染
docs/                      需求、架构、平台目录、设计规范、CI 说明
project.yml                XcodeGen 工程配置（Apple 端工程由此生成）
```

## 构建

### Apple 端（macOS / iOS）

需要完整 Xcode。工程由 XcodeGen 从 `project.yml` 生成：

```sh
zsh scripts/generate-project.sh     # 生成/更新 CheckToken.xcodeproj
swift test                          # 核心测试
zsh scripts/build-local.sh          # macOS Release 通用包（arm64 + x86_64）
zsh scripts/make-dmg.sh             # 本地 DMG：dist/CheckToken-<版本>.dmg
```

iOS 目标为 `CheckTokeniOS`（应用）与 `CheckTokeniOSWidget`（小组件）：

```sh
xcodebuild -project CheckToken.xcodeproj -scheme CheckTokeniOS \
  -destination 'generic/platform=iOS' build
```

**签名说明**：macOS 小组件扩展必须处于已签名状态系统才会加载，否则桌面无法添加小组件。`scripts/sign-local.sh` 按「框架 → 小组件扩展 → 主程序」顺序签名并展开 App Group 变量；未配置更新源时会关闭 Sparkle 自动检查，启动不会弹更新授权框。

### Android

```sh
cd android && ./gradlew :app:assembleDebug
```

Debug APK 位于 `android/app/build/outputs/apk/debug/app-debug.apk`。用 Android Studio 打开 `android/` 可直接真机调试。

### Windows

```sh
cd windows/CheckToken.Windows
dotnet publish CheckToken.Windows.csproj -c Release -r win-x64 --self-contained false -o publish
```

## 应用图标

所有图标由 `swift scripts/render-icons.swift <仓库根目录>` 统一生成：macOS AppIcon（16–512 各 1x/2x）、iOS 单张 1024 满幅图、Android 自适应图标（5 个密度 + Android 13 主题单色层 + 旧式启动图）、Windows `.ico`（16/24/32/48/64/128/256）。各平台尺寸槽位与系统选取规则见 [docs/icon-spec.md](docs/icon-spec.md)。

## CI 与发布

- `.github/workflows/build.yml`：push / PR 时并行编译四个平台，产物以 artifact 上传（macOS DMG、iOS App、Android APK/AAB、Windows 可执行包）。
- macOS / iOS 作业需要 `macos-latest` runner：公开仓库在免费套餐下即可运行；私有仓库需付费套餐，否则这两个作业会被取消。
- `.github/workflows/release.yml`：推送 `v*` 标签时，用 GitHub Secrets 中的证书完成 Developer ID 签名与 Apple 公证，产出可分发的 DMG。

仓库命名建议、敏感信息审计结论、所需 Secrets 清单与发布步骤见 [docs/github-ci.md](docs/github-ci.md)。

## 安全与隐私

- 仓库内不包含任何真实凭证、证书或私钥；`Config/Local.xcconfig`、证书与描述文件均已排除在版本控制之外。
- 用户凭证只保存在对应设备的系统安全存储中，不写入小组件快照、不写入日志、不参与任何统计。
- 所有平台请求均从设备直接发往所选平台，工程不提供中转服务。
- 应用仅在用户主动配置后才会访问对应平台接口。

## 文档

- [产品需求评审稿](docs/requirements-draft.md)
- [架构调研与演进方案](docs/architecture.md)
- [平台与额度查询目录](docs/provider-catalog.md)
- [三端 UI 设计规范](docs/platform-ui-spec.md)
- [视觉与响应式规范](docs/design-system.md)
- [小组件与后台刷新支持矩阵](docs/widget-support.md)
- [应用图标规范](docs/icon-spec.md)
- [GitHub 仓库与 CI 配置](docs/github-ci.md)

## 许可证

本仓库尚未包含 LICENSE 文件。若计划公开分发，请先补充许可证与版权声明。
