# CheckToken 跨平台产品需求（评审版）

状态：三端范围与产品方向已更新；进入 UI 原型和跨平台工程拆分评审  
调研日期：2026-12-26

## 1. 产品目标

CheckToken 是一个本地优先的 AI 平台额度与用量总览工具。用户在任一设备上添加多个平台和多个账号，输入平台 API Key 后，由应用按配置周期查询官方开放的数据，并在一个总览页并列显示剩余量、当前用量、重置/周期截止倒计时、更新时间和异常状态。

用户不用逐个平台打开控制台查看。不同平台的资源单位和统计口径不相同，因此总览统一呈现、按平台分组比较，但不把美元、Token、积分、请求数等混成一个“总余额”。

首版保持无产品账号、无云端中转的本地模式。每台设备独立保存账号和 API Key；暂不跨 macOS、Windows、Android 自动同步。用户可以在三端分别配置相同平台账号。

## 2. 目标平台和交付

| 平台 | 首版最低版本建议 | 原生技术 | 交付 |
| --- | --- | --- | --- |
| macOS | 14 Sonoma | SwiftUI、Swift Charts、WidgetKit | Universal 2（Intel x86_64 + Apple Silicon arm64）签名公证 DMG；可选 PKG |
| Windows | Windows 11 22H2（建议基线） | C#、WinUI 3 / Windows App SDK | MSIX 为主；可提供签名安装器 |
| Android | Android 8.0 / API 26（待依赖验证） | Kotlin、Jetpack Compose | Google Play AAB；侧载 APK |

Windows 11 22H2 作为产品基线是工程建议，发布前需按 Windows App SDK 和 Widget API 实际最低版本验证。Windows Widgets 面向 Windows 11 Widgets Board，桌面 Win32 provider 需打包注册。Android 侧最低 API 26 是建议，需由最终依赖、目标设备测试和发布渠道政策确认。

### 2.4 本地开发与调试环境

- Android：使用开发机 macOS 上已安装的 Android Studio、Android SDK 和 Android Emulator 调试；支持 Android Studio 模拟器及 USB 真机。当前机器已检测到 Android Studio、SDK platform-tools、build-tools、Android 31/32/36/37 平台和 Java 21；尚未连接 Android 真机，模拟器是否可启动需在 Android 工程建立后验证。
- Windows：使用本机 Parallels Desktop 中的 Windows 11 VM 打开、构建和调试 Windows app。当前机器已检测到名为“Windows 11”的 VM，状态为 stopped；继续时在用户需要调试 Windows 端时启动它。
- GitHub Actions 仍作为持续集成和发布检查；不替代本地 Android Studio 与 Parallels VM 的交互调试。

## 3. 首批平台与查询能力

所有展示字段按接口实际响应决定。能力缺失时显示“平台未提供”，不计算猜测值。每项数据均记录来源、统计范围、单位、周期、抓取时间和新鲜度。

| Provider | 凭证/区域 | 当前可用能力（以官方接口为准） | 不应推导 |
| --- | --- | --- | --- |
| MiniMax M Plan | M Plan Key；中国区/国际区分别配置 | 套餐余量；5 小时窗口和周窗口；接口可返回的重置信息 | 不从余量反推历史调用量；未知 schema 字段不猜测 |
| 小米 MiMo | 普通 `sk-` Key | 账号余额、UTC 日用量/账单（接口支持范围内） | 不虚构小时级数据；多个同账号 Key 的账号级结果不可重复累加 |
| 小米 MiMo Token Plan | `tp-` Key | 个人套餐积分总额、已用、剩余、周期截止时间 | 积分不可与 Token、现金余额直接相加 |
| DeepSeek | API Key | 账户余额和币种 | 余额不等于用量；该接口不提供调用历史或重置倒计时 |

新增 Provider 必须先通过“能力表 + 真实样例/官方 schema + 脱敏 fixture 测试”评估，不能为填满 UI 而虚构指标。API Key 只能使用平台正式支持的查询接口，不采集平台账号密码。

### 3.1 统一指标数据模型

每条指标至少包含：`provider`、`accountId`、`metricKind`、`value`、`unit`、`scope`、`periodStart`、`periodEnd/resetAt`、`fetchedAt`、`source`、`freshness`、`confidence`。`metricKind` 至少区分余额、套餐剩余、套餐已用、套餐总量、Token 用量、请求数、费用和限流值。

- 只在单位、口径、周期和账号覆盖范围完全相同时聚合。
- 默认显示“所有账号”的分组卡片，不提供跨单位数值求和。
- 同一账号不同 Key 若返回账号级数据，标记可能重复并阻止重复计入统计。
- 倒计时只由服务端明确返回的时间点计算；没有时间点则显示“未提供”。
- 历史曲线的粒度不超过数据源粒度。定时采样的余额变化标记为“本地采样”，不称作平台调用量。

## 4. 用户核心流程

1. 用户启动应用，看到“总览”；首次使用时显示添加平台引导。
2. 点“添加账号”，先选择平台，再按平台选择凭证类型/区域，输入账号别名与 API Key。
3. 点击“测试并添加”。应用安全保存密钥，单独验证此账号，显示接口实际支持的能力预览。
4. 添加完成后立即拉取一次数据；此后按用户开启的自动刷新计划更新。
5. 总览并列显示所有平台和账号。每张卡片明确显示主指标、单位、剩余量或余额、重置倒计时（若有）、同步时间及状态。
6. 用户可从卡片进入详情，查看平台原始统计口径、趋势、模型/账单分项和最近错误。

## 5. 统一信息架构及三端界面设计

详细视觉规范见 [`platform-ui-spec.md`](platform-ui-spec.md)。三端共用产品语言、颜色语义、指标规则和组件内容优先级；采用平台原生导航、布局与交互，不强行把 macOS 窗口缩成手机页。

### 5.1 总览必须回答的问题

- 当前监控了多少个账号，多少正常、需要关注、已失效？
- 每个账号当前可用量是多少、单位是什么？
- 哪些平台有套餐重置/周期结束时间，距离该时间还有多久？
- 当前数据是什么时候抓取的，是否过期或刷新失败？
- 所有账号的列表是否可以按平台、状态、能力和收藏筛选？

### 5.2 卡片内容顺序

1. Provider 标识 + 账号别名 + 连接状态
2. 最有用的主指标（例如剩余积分、Token Plan 余量或账户余额）及单位
3. 已用/总量或进度条（只有服务端提供且口径明确时）
4. 重置/周期倒计时（有明确 resetAt/periodEnd 时）
5. 最近更新时间、自动刷新状态、错误摘要
6. 刷新、编辑、详情操作

### 5.3 统计图

柱状图展示可比的离散用量（日用量、模型分布、费用分类）；折线图展示按真实粒度获得的时间趋势。图例必须标注单位、时区、平台和数据来源。缺失历史不补零；首次安装后历史不足时显示解释和采样开始时间。

## 6. 自动刷新与后台行为

- 自动刷新总开关；开启后可设刷新周期，默认 15 分钟。首选档位：15 分钟、30 分钟、1 小时、3 小时；macOS/Windows 可额外提供 5 分钟，但明确系统负载和平台限流影响。平台限流时单账号退避，不拖慢其他账号。
- “允许后台刷新”是单独开关。关闭时只在应用运行期间刷新；打开时使用各平台系统后台能力，并在状态中显示“系统可能延后”。
- Android WorkManager 周期任务下限为 15 分钟，且是尽力调度，会受 Doze、省电策略和厂商限制；不承诺准点。Widget 更新由系统和应用刷新结果共同触发。
- macOS 通过登录项/LaunchAgent 继续刷新；睡眠、关机、网络中断期间不执行，恢复后补刷。WidgetKit 时间线更新由系统管理，非精确闹钟。
- Windows 可用 MSIX 打包应用启动任务/用户态后台机制完成后台刷新；设备睡眠、关机或策略限制时不保证。Widgets Board 内容从本地脱敏快照获取。
- 刷新策略显示最近成功时间、最近尝试时间、下一次计划时间（计划值不是保证值）。手动刷新始终可用。

## 7. 安全、隐私与同步

- API Key 不离开本机，不发送到 CheckToken 自有服务器；请求仅发往对应 Provider 官方 API。
- macOS 使用 Keychain；Windows 使用当前用户范围的 DPAPI 加密凭据，不启用 machine scope 或凭据漫游；Android 使用 Android Keystore 保护用于加密本地 secret 的密钥。Key 不进入普通 JSON、日志、崩溃报告或 Widget 快照。
- 所有平台使用 TLS；错误记录脱敏，不记录完整请求头和响应中的敏感字段。
- Widget 只读本地脱敏快照，不直接持有 API Key 或请求 Provider。
- 首版无云同步、无远程监控服务、无产品账号。跨设备需要用户分别配置。后续若增加同步，必须作为独立方案重新评审端到端加密、密钥托管、删除和备份边界。

## 8. 本地历史与图表

- 默认保留 90 天，可在设置中清除历史/导出脱敏诊断。
- 只保存 UI 所需的结构化指标与抓取时间，不保存原始完整响应。
- 采集失败保留最后成功快照，并醒目标注过期时间和错误。
- 趋势查询区间至少支持 24 小时、7 天、30 天、90 天；实际分辨率按 Provider 能力呈现。

## 9. 小组件支持矩阵

| 平台 | 系统入口 | 首版设计 | 调度限制 |
| --- | --- | --- | --- |
| macOS | 桌面 WidgetKit 小/中/大尺寸 | 多账号总览、单账号聚焦、异常提示 | WidgetKit 控制时间线刷新，不保证 15 分钟准点 |
| Windows 11 | Widgets Board | 聚合摘要和最多数个账号卡片，可点回应用 | 需要打包注册 provider；Widgets Board 宿主掌控展示和唤醒 |
| Android | Launcher App Widget（小/中尺寸） | 数值摘要、1–3 个账号、点按进入详情 | AppWidget 更新频率不能当成定时保证；由 WorkManager/应用结果更新本地视图 |

Windows Widgets 与桌面悬浮窗/桌面挂件不是同一概念。首版只做系统 Widgets Board provider；如后续需要始终显示在桌面上的浮窗，需要单独的需求与交互设计。

## 10. 架构决策建议

- 三端 UI、密钥仓库、后台调度、Widget、系统权限和安装包均采用各自原生实现。
- 共用一份 Provider 能力契约、响应 fixture、错误码约定、单位和聚合规则。首阶段不把现有 Swift core 直接搬成跨平台运行时；它只服务 macOS。
- 将 Provider adapter 按官方 API 的请求、字段映射与测试夹具规范实现。架构评审后可考虑抽取跨平台纯模型/解析模块；任何共享方案不得阻塞原生 Widget 与 Keychain/Keystore 集成。
- 当前工程是 SwiftUI macOS 原型/实现，保留为 macOS 子工程并迁移其已验证的平台 adapter、图表规则、Keychain/历史实现；新增 Windows 与 Android 独立 app 目录和各自 CI。

## 11. 版本计划

### Phase 0：本轮调研与设计

- 现有工程盘点与能力矩阵（已开始）
- 官方 API、后台任务、凭据安全、Widget 的平台差异核对
- 完成三端 UI 规范和实现架构评审
- 验证真实 API response fixture，审查旧代码中的接口 schema 与单位

### Phase 1：跨平台 MVP

- 多账号添加/测试/编辑/删除
- 三个 Provider（MiniMax、MiMo、DeepSeek）按接口能力查询
- 三端集中总览、详情、历史图表与自动刷新设置
- 三端本地凭据保护
- 每个平台一个系统小组件 MVP
- 本地历史 90 天、错误/过期状态
- 三端分别打包、签名、版本发布

### Phase 2：增强

- 新 Provider、OAuth（官方支持时）、通知、配置迁移/导入导出
- 评估可选的端到端加密同步
- 更丰富 Widget 尺寸、模型/账单过滤、预算功能（若需求恢复）

## 12. 验收标准

1. macOS Intel 与 Apple Silicon 均可安装启动；Windows 11 可安装；Android 支持范围内可安装。
2. 用户可选择 Provider、输入 API Key、测试连接，并添加同平台多个账号。
3. 所有账号在同一个总览页并列；新增一个账号不需要单独打开 Provider 控制台查看数据。
4. 每项显示指标的单位、范围、抓取时间可追溯；不支持的字段显示 unavailable 状态，不生成假数据。
5. DeepSeek 不出现虚构的重置时间/Token 用量；MiMo 日用量不插值成小时数据；MiniMax 窗口独立显示。
6. 自动刷新开关和周期生效；后台刷新明确显示系统约束；一个账号失败不影响其他账号。
7. 趋势图可切换柱状/折线，并忠实反映源数据粒度和单位。
8. Widget 不包含密钥，呈现最近快照和更新时间；主应用刷新后能请求小组件更新。
9. 三端凭据落在各自系统安全存储中；无产品服务器收到 Key。
10. 三端关键页面支持深色外观、缩放/动态字体、键盘或无障碍交互。

## 13. 待评审但不阻塞原型

- Windows 最低支持版本最终锁定 Windows 11 22H2 还是更高版本（取决于正式 Widgets provider 与 WinAppSDK 验证）。
- Android 最低 API 26 是否保留；若关键加密/Widget 依赖提高最低版本，则在工程验证后上调。
- Windows 首发是否同时发布 Store/MSIX 与独立签名安装器。建议先完成 MSIX + 侧载 CI，再确定 Store 上架。
- 跨端配置迁移仅考虑用户显式导入导出；不做静默同步。

## 14. 官方资料（核对日期：2026-12-26）

- MiniMax M Plan FAQ（查询接口、5 小时和周重置窗口）：<https://platform.minimax.io/docs/m-plan/faq>
- MiMo 账务查询更新记录：<https://mimo.mi.com/docs/zh-CN/updates/feature/platform>
- MiMo 余额：<https://mimo.mi.com/docs/zh-CN/api/asset/balance-get>
- MiMo Token Plan 余量：<https://mimo.mi.com/docs/zh-CN/api/asset/credits-get>
- MiMo 日用量：<https://mimo.mi.com/docs/zh-CN/api/asset/consumption-get>
- DeepSeek 余额：<https://api-docs.deepseek.com/zh-cn/api/get-user-balance/>
- Windows Widgets 概览及 provider 方式：<https://learn.microsoft.com/windows/apps/develop/widgets>
- Windows Widget provider（打包 Win32 app）：<https://learn.microsoft.com/en-us/windows/apps/develop/widgets/widget-providers>
- Android WorkManager 周期任务：<https://developer.android.com/develop/background-work/background-tasks/persistent/getting-started/define-work>
- Android app widgets：<https://developer.android.com/develop/ui/views/appwidgets>
- Android Keystore：<https://developer.android.com/privacy-and-security/keystore>
- Apple WidgetKit 时间线：<https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date>
- Apple SMAppService：<https://developer.apple.com/documentation/servicemanagement/smappservice>
