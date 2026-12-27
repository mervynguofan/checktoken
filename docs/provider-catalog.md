# AI 平台与额度查询目录

调研基准日：2026-12-26（Asia/Shanghai）  
用途：记录各服务商、凭证和可自动采集的数据边界，指导 CheckToken 的接入顺序。此目录区分“能调用模型”和“能查询账户/套餐数据”，不把前者当作后者。平台清单以本文件和 `docs/platform-catalog.tsv` 为准；设计参考截图只保留在本机，不随仓库分发。

## 能力标记

- **账户查询**：平台提供适合定期只读查询的账户余额或套餐接口。
- **组织报表**：通常要组织管理员权限，返回组织/项目级用量或费用，不等于个人订阅余量。
- **请求用量**：仅在模型响应中返回单次请求 token 统计；需应用自己发起请求才能采集。
- **本机登录态**：需读取 CLI/桌面客户端 OAuth 或网页会话，移动端无法直接复用，接口可能变化。
- **网关自定义**：不同部署可能更改路径、认证头和响应结构，需要用户填写适配规则。
- **待验证/不支持**：没有确认稳定、公开且适合自动刷新的官方接口时，不显示虚构余额。

## 已有适配器

| 平台 | 凭证与入口 | 可查询数据 | 自动刷新状态 | 重要边界 |
| --- | --- | --- | --- | --- |
| MiniMax M Plan | M Plan Key；选择中国区或国际区 | 新版 FAQ 查询接口报告模型、窗口使用比例、窗口结束/剩余时间；可能报告无限制窗口 | 三端适配器已迁移到新版路径/字段并有脱敏 Swift fixture；真实 M Plan Key 在线验证仍待补充 | 普通模型 API Key 不代表能查套餐余量。按官方新字段显示已用比例和重置倒计时；无限制窗口不能伪造百分比 |
| 小米 MiMo | 普通 `sk-` Key；Token Plan `tp-` Key | 普通 Key：余额、按日模型调用/Token；Token Plan：套餐积分与周期 | 已实现 | 余额可能是账户级，不一定只属于当前 Key；日用量受官方日期范围限制。Token Plan 区域/接口由官方文档指定 |
| DeepSeek | 普通 API Key | 账户余额和货币单位 | 已实现 | 余额接口不提供套餐重置倒计时或完整日用量历史；只能展示余额与更新时间 |

### MiniMax 新旧接口迁移注意

工程曾使用 `/{v1}/token_plan/remains` 路径和 `*_remaining_percent` 一类旧字段；三端适配器现已迁移新版路径与百分比字段。MiniMax 官方 M Plan FAQ 当前说明的查询路径为：

- 国际区：`GET https://api.minimax.io/backend/account/token_plan/remains_percent`
- 中国区：`GET https://api.minimaxi.com/backend/account/token_plan/remains_percent`

官方字段包括 `model_remains`、`current_interval_used_percent`、`current_interval_total_percent`、`current_interval_end_time`、`current_interval_remains_time`，以及周窗口对应字段。百分数字段以字符串形式出现；周期时间字段为毫秒。每个模型窗口有状态字段（例如正常、未开始、已耗尽、无限制），必须按官方 FAQ 映射。当前有脱敏 Swift fixture 覆盖百分比、毫秒时间和无限制窗口；仍需补 Android/Windows fixtures 及真实账号在线验证。

## 候选平台清单

以下为截图中出现的主要名称，按查询模型归类。名称只表示目录候选，不表示 CheckToken 已接入。

| 平台/平台族 | 建议查询方式 | 凭证/权限 | 当前结论 |
| --- | --- | --- | --- |
| OpenAI API | 官方 Usage/Costs 组织报表 | 组织管理员/API 管理权限；普通项目 Key 通常不能读取组织报表 | 候选；费用/请求统计，不是个人 ChatGPT/Codex 订阅余量 |
| Anthropic API | Admin Usage/Cost 报表 | 组织管理员凭证 | 候选；组织级数据，不是 Claude Pro/Max 订阅余量 |
| GitHub Copilot | Copilot 使用指标 API | 企业/组织管理员范围及相应权限 | 候选；不能代表个人订阅 token 余额 |
| OpenRouter | Key 信息/使用限制接口 | OpenRouter API Key | 优先候选；可按 Key 查额度/使用信息，接入前需锁定官方字段与免费/付费 Key 行为 |
| Gemini / Gemini CLI | 模型响应 usage metadata；云项目配额另看 Cloud Monitoring | Gemini API Key 或 GCP 项目权限 | 请求用量可记录；没有确认通用个人账户余量接口。CLI OAuth 不纳入 API Key 适配 |
| Moonshot/Kimi、xAI、智谱 BigModel、StepFun、Novita、DeepInfra、Fireworks、Hyperbolic、Chutes、Synthetic、Requesty、Vercel AI Gateway、AIHubMix、ZenMux | 各自官方账单/Key 用量/组织报表 | 供应商各异，常需组织或账户管理权限 | 待逐家核对；不能由兼容 OpenAI 的推理 API 推断有余额查询 |
| GLM/Z.ai、MiniMax、豆包 Coding Plan、百炼 Coding Plan、Qoder、OpenCode Go/Zen、Command Code | 套餐专属控制台/API | 专用套餐 Key 或账户身份 | 需按具体套餐文档逐项验证；普通模型 Key 不等于 Coding Plan 凭证 |
| Ollama | 本机/自建服务状态与运行指标 | 本地网络或服务凭证 | 没有云账户额度概念；后续可作为本机运行状态插件 |
| New API / One API 衍生站点、Sub2API | 部署方管理 API 或自定义站点 | 站点 URL、站点 Key/管理员凭证 | 网关差异大；后续做自定义适配，严禁假设统一 API |
| Cursor、Windsurf/Codeium、Kiro、Trae、Zed、JetBrains AI、Augment、Cline、Kilo Code、Warp、Amp、Factory、Devin、Antigravity、Codex、Gemini CLI、Muse Code、WorkBuddy、Perplexity、Poe、Grok、Kimi 客户端 | 官方账户页、CLI 登录态或客户端用量 | OAuth/浏览器会话/订阅账号 | 暂不通过抓取私有网页接口自动查询；若官方开放正式 API 再单独评估 |

## 接入优先级

1. **P0：修复已有三家适配器并做响应 fixture**：MiniMax 新接口兼容；MiMo 与 DeepSeek 保持能力边界和数据范围说明。
2. **P1：OpenRouter**：调查 Key info 的官方认证、返回字段和速率限制，适合 API Key 账户卡片。
3. **P2：OpenAI/Anthropic/GitHub Copilot 组织报表**：设计管理员凭证、组织/项目范围与权限提示；个人账户入口不能误导为套餐余量。
4. **P3：自定义网关**：用户填写 HTTPS base URL、认证头类型、查询路径、JSON 字段映射、单位和重置字段；内置测试与脱敏预览。
5. **单独评估**：各家的 Coding Plan、消费者订阅及本机 CLI OAuth。没有稳定公开接口时标为“暂不支持”，不要逆向后台接口作为默认方案。

## 官方资料入口

- MiniMax M Plan FAQ：<https://platform.minimax.io/docs/m-plan/faq>
- DeepSeek 查询余额：<https://api-docs.deepseek.com/zh-cn/api/get-user-balance/>
- 小米 MiMo 平台 API 文档：<https://platform.xiaomimimo.com/>
- OpenAI Usage API：<https://platform.openai.com/docs/api-reference/usage>
- Anthropic Admin API：<https://docs.anthropic.com/en/api/admin-api>
- GitHub Copilot metrics：<https://docs.github.com/en/rest/copilot/copilot-usage-metrics>
- OpenRouter API 文档：<https://openrouter.ai/docs/api-reference/limits-and-endpoints>
- Google Gemini usage metadata：<https://ai.google.dev/gemini-api/docs/usage-metadata>
- Microsoft Graph Copilot usage reports：<https://learn.microsoft.com/graph/api/resources/copilot-usage-user-detail>

官方接口的权限、路径和字段可能调整。新增适配前必须再次查阅对应官方文档，并保存脱敏响应样例、字段单位、账号范围、刷新限制和错误映射。
