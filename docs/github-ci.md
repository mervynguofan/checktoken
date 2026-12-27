# GitHub 仓库与 CI 配置

## 仓库命名建议

| 名称 | 说明 |
|---|---|
| `checktoken` | **推荐**。与应用名、Bundle ID `com.guofan.checktoken` 一致，仓库地址最短，发布页与安装包名字对得上 |
| `agent-token` | 若希望与本地工作区目录 `agent_token` 保持一致，或未来要收录同系列工具 |
| `check-token` | `checktoken` 被占用时的退路；语义相同，只是多了连字符 |

无论选哪个，代码里的 Bundle ID、App Group、Keychain service 都不需要跟着改——它们是安装到用户设备上的标识，与仓库名无关。

## 敏感信息审计结论（2026-12-27）

仓库内**不包含**任何真实凭证：

- 没有 API Key、Access Token、密码、私钥或证书文件（`.p12` / `.cer` / `.p8` / `.mobileprovision` 均无）。
- `Config/Local.xcconfig` 只存在于本机，已被 `.gitignore` 排除；仓库内只有 `Config/Local.xcconfig.example` 占位模板。
- `Config/Shared.xcconfig` 中的 `DEVELOPMENT_TEAM`、`SPARKLE_FEED_URL`、`SPARKLE_PUBLIC_KEY` 全部为空值。
- Android 的 `local.properties`（本机 SDK 路径）由 `android/.gitignore` 排除。
- 生成的 `CheckToken.xcodeproj` 不含任何绝对路径（已核对 `project.pbxproj`）。
- 单元测试里只有占位密钥 `test-key`。
- 用户凭证从不写入源码：macOS/iOS 用 Keychain，Android 用 Keystore + AES-GCM，Windows 用 DPAPI，全部只落在各自设备上。

需要留意的**非密钥信息**（公开仓库属正常）：

- Bundle ID 与 App Group `group.com.guofan.checktoken`、Keychain service `com.guofan.checktoken.credentials` 属于应用标识，不是秘密，但能看出账号归属。
- 设计参考截图（`docs/参考设计/`）来自第三方产品界面，已通过 `.gitignore` 排除，只保留在本机，不随仓库提交；仓库内的平台清单以 `docs/provider-catalog.md` 与 `docs/platform-catalog.tsv` 为准。

## 自动化流水线

| 文件 | 触发 | 产出 |
|---|---|---|
| `.github/workflows/build.yml` | push / PR / 手动 | macOS 通用 App + DMG、iOS App 与小组件、Android APK + AAB、Windows 可执行包 |
| `.github/workflows/release.yml` | 推送 `v*` 标签 / 手动 | Developer ID 签名 + Apple 公证后的 macOS DMG |

所有构建产物以 artifact 形式上传到 Actions 运行页，无需在仓库里存放二进制。

### 流水线里的关键点

- macOS / iOS 依赖 XcodeGen：流水线先 `brew install xcodegen`，再执行 `FORCE_GENERATE=1 zsh scripts/generate-project.sh` 重新生成工程（脚本优先使用 `scripts/tools/xcodegen`，其次 PATH，最后才联网下载）。
- macOS 构建 `ARCHS='arm64 x86_64'` 通用包；iOS 与 Android 使用未签名构建，因此流水线不产出可分发的 `.ipa`/已签名 `.aab`，只做编译验证与未签名产物。
- Android 需要 JDK 21；SDK 使用 runner 自带版本并接受许可，缺少的 platform 由 Gradle 自动下载。**不要**使用 `android-actions/setup-android@v3`：它会尝试安装已被下线的 `tools` 包，导致作业失败。
- Windows 需要 .NET 10 SDK。
- runner 标签使用 `macos-latest`。`macos-14` 在当前 GitHub 上指向已不支持的 arm64 配置，作业会在分配 runner 阶段被取消（注解 `The configuration 'macos-14-arm64-us-default' is not supported`）。

### 仓库可见性对 CI 的影响

`detect-visibility` 任务会实时查询仓库可见性，据此决定是否执行 macOS 与 iOS 作业：

- **公开仓库**：GitHub 免费套餐提供 macOS runner，四个平台全部编译。
- **私有仓库 + 免费套餐**：GitHub 不为私有仓库分配 macOS runner，这两个作业会被直接取消。此时 macOS / iOS 只能在本机或付费套餐下构建。

若仓库改回私有，Android 与 Windows 作业仍然正常运行。

## 发布签名需要的 GitHub Secrets

在仓库 `Settings → Secrets and variables → Actions` 中添加（全部为可选，只有打标签发布时才需要）：

| Secret | 内容 | 获取方式 |
|---|---|---|
| `DEVELOPMENT_TEAM` | Apple Team ID | Apple Developer 账号 |
| `MACOS_CERTIFICATE_BASE64` | Developer ID Application 证书 `.p12` 的 base64 | 钥匙串导出后 `base64 -i cert.p12` |
| `MACOS_CERTIFICATE_PASSWORD` | 导出时设置的密码 | 自定 |
| `MACOS_CERTIFICATE_NAME` | 证书名，如 `Developer ID Application: Name (TEAMID)` | `security find-identity -v -p codesigning` |
| `NOTARY_KEY_ID` | App Store Connect API Key ID | Apple 开发者后台 |
| `NOTARY_ISSUER_ID` | Issuer ID | 同上 |
| `NOTARY_PRIVATE_KEY_BASE64` | 私钥 `.p8` 的 base64 | 同上 |
| `SPARKLE_FEED_URL` | appcast.xml 的 HTTPS 地址 | GitHub Pages 或 Release |
| `SPARKLE_PUBLIC_KEY` | Sparkle Ed25519 公钥 | `generate_keys` 生成的私钥所对应的公钥 |

Android 上架签名另需 `ANDROID_KEYSTORE_BASE64`、`ANDROID_KEYSTORE_PASSWORD`、`ANDROID_KEY_ALIAS`、`ANDROID_KEY_PASSWORD`。

## 上传步骤

```sh
cd /Users/guofan/Documents/Tools/Github/agent_token/check_token
git remote add origin https://github.com/<你的账号>/checktoken.git
git add -A
git commit -m "初始化 CheckToken 多平台工程"
git branch -M main
git push -u origin main
```

推送后：

1. 打开仓库的 Actions，`build` 工作流会自动跑四个平台的编译，产物在运行页下载。
2. 需要 Sparkle 自动更新时：把 `dist/updates/appcast.xml` 放到 GitHub Pages 或 Release，并在 Secrets 里填 `SPARKLE_FEED_URL` 与 `SPARKLE_PUBLIC_KEY`。
3. 需要正式公证包时：配置好上面的 Secrets 后打标签 `git tag v0.1.0 && git push origin v0.1.0`，`release` 工作流会产出已公证的 DMG。
