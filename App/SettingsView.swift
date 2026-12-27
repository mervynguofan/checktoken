import CheckTokenCore
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                PageHeader(
                    eyebrow: "Preferences",
                    title: "设置",
                    subtitle: "控制本机查询频率、历史保留和应用版本更新"
                )

                Panel {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("数据刷新").font(.headline)
                        Toggle("自动刷新", isOn: Binding(
                            get: { model.document.settings.automaticEnabled },
                            set: { enabled in
                                var settings = model.document.settings
                                settings.automaticEnabled = enabled
                                if !enabled { settings.backgroundEnabled = false }
                                model.updateSettings(settings)
                            }
                        ))
                        Toggle("关闭应用窗口后继续在本机刷新", isOn: Binding(
                            get: { model.document.settings.backgroundEnabled },
                            set: { enabled in
                                var settings = model.document.settings
                                settings.backgroundEnabled = enabled
                                model.updateSettings(settings)
                            }
                        ))
                        .disabled(!model.document.settings.automaticEnabled)

                        Picker("刷新间隔", selection: Binding(
                            get: { model.document.settings.intervalMinutes },
                            set: { interval in
                                var settings = model.document.settings
                                settings.intervalMinutes = interval
                                model.updateSettings(settings)
                            }
                        )) {
                            Text("5 分钟").tag(5)
                            Text("15 分钟").tag(15)
                            Text("30 分钟").tag(30)
                            Text("1 小时").tag(60)
                            Text("3 小时").tag(180)
                        }
                        .frame(maxWidth: 280)
                        .disabled(!model.document.settings.automaticEnabled)

                        Text("系统休眠或关机时不会采集；恢复后按当前设置继续。小组件的显示刷新由 macOS 调度。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Panel {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("本地历史").font(.headline)
                        Picker("保留时长", selection: Binding(
                            get: { model.document.settings.retentionDays },
                            set: { days in
                                var settings = model.document.settings
                                settings.retentionDays = days
                                model.updateSettings(settings)
                            }
                        )) {
                            Text("30 天").tag(30)
                            Text("90 天").tag(90)
                            Text("180 天").tag(180)
                            Text("365 天").tag(365)
                        }
                        .frame(maxWidth: 280)
                        Text("历史与快照仅保存在本机；不同单位和账号范围不会自动合并。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Panel {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("应用版本").font(.headline)
                        HStack {
                            Text("当前版本 \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "开发版")")
                            Spacer()
                            Button("检查更新") { model.updater.checkForUpdates() }
                                .disabled(!model.updater.isConfigured)
                        }
                        if !model.updater.isConfigured {
                            Text("正式发布前需要配置 HTTPS 更新源和 Sparkle 公钥。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("每天自动检查新版本；可用更新会在退出应用时安装。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .frame(maxWidth: 900, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }
}
