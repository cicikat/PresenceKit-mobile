# docs/README.md - 文档索引

三仓文档总入口：[`PresenceKit/docs/README.md`](https://github.com/cicikat/PresenceKit/blob/main/docs/README.md)。
生活记录的后端契约见 [`PresenceKit/docs/modules/companion/life-records.md`](https://github.com/cicikat/PresenceKit/blob/main/docs/modules/companion/life-records.md)，
手机接入与当前状态见本仓 [`backend/integration.md`](backend/integration.md)。

本目录按主题分区归档 `PresenceKit-mobile` 的项目文档（分区 ↔ 代码模块映射见下表）。根目录 `AGENTS.md` 是协作者入口（含文档规范），`ARCHITECTURE.md` 是架构总览。文档纪律与后端同口径：现行文档只写现行结论，过程记录（工单、验收、交付快照）完工后删除或沉淀，git 历史可考古；带工单号/日期的文件名不进现行区。

| 文档 | 代码模块 | 内容 |
|---|---|---|
| `overview/project-snapshot.md` | 全局 | 当前项目状态、目录和功能边界 |
| `roadmap-notes.md` | 全局 | 仍未拍板的路线与后续议题；不作为 current implementation authority |
| `mobile/flutter-structure.md` | `lib/` 全部 | Flutter 模块边界、状态所有权、生命周期与结构门禁 |
| `mobile/reliable-message-delivery.md` | controllers/chat、services | 发件队列、收件 inbox、ACK/游标、期限与取消、跟随与阅读位置 |
| `mobile/chat-history-and-tools.md` | controllers/chat | 历史对账、工具回执消费与思考锚点 |
| `mobile/conversation-calendar.md` | controllers（calendar） | 聊天情况统计页与配色契约 |
| `mobile/localization.md` | lib/l10n | Flutter 中英文、本地化键和语言偏好持久化契约 |
| `mobile/color-mods.md` | controllers（theme） | 多颜色预设、浏览器导出和 `mods/` 打包契约 |
| `mobile/background-notification-design.md` | 原生通知 | 后台通知与前台服务的设计说明（协议以 mobile-channel 为准） |
| `mobile/settings-and-notifications.md` | 设置/原生通知 | 设置消费者与作用域盘点、通知最短开启方式及中继/FCM 依赖 |
| `mobile/dream-wake-and-reveal.md` | controllers（dream） | Dream 退出判定与分段展示 |
| `mobile/dream-flow-appearance.md` | widgets（dream） | 梦境流体外观（Shader）与预设结构 |
| `mobile/messenger-visual-reference.md` | widgets（chat） | 微信风格布局的视觉换算数据 |
| `mobile/auto-bookkeeping.md` | finance（已删除） | 自动记账已于 2026-12-10 工单 D 删除，原文见 docs/archive/auto-bookkeeping-removed-2026-12-10.md |
| `mobile/auto-bookkeeping-open-source-review.md` | finance（已删除功能的决策记录） | 330 选型固定版本审计（决策记录，功能已于 2026-12-10 工单 D 删除） |
| `android/native-capabilities.md` | android 原生 | Android 原生权限、MethodChannel、服务和安全边界 |
| `android/device-lifecycle-matrix.md` | android 原生 | 真机生命周期验收矩阵（+ 同目录 JSON，测试守格式） |
| `android/instrumented-testing.md` | android 测试 | 模拟器 instrumented 测试范围与证据边界 |
| `android/release-signing-and-upgrade.md` | 发布 | release 签名 identity 与升级权威说明 |
| `v1-release-readiness.md` | 发布 | v1 发布就绪度与签名 lineage 审计（blocked 决策记录） |
| `backend/integration.md` | services/api | 手机端接入说明：连接、鉴权、会话 scope、接口面分组索引 |
| [PresenceKit/docs/contracts/three-repo/](https://github.com/cicikat/PresenceKit/tree/main/docs/contracts/three-repo) | 跨仓 | 三仓接口、跨端设置/观测和调用链总账（后端仓契约目录，唯一权威） |
| `protocols/mobile-channel.md` | services/api + 原生 | mobile channel 主动消息、poll/ack、behavior metadata 协议权威 |
| `protocols/relay-publish-contract.md` | 原生中继 | 推送中继发布契约与信号语义 |
| `protocols/phone-control-protocol.md` | 原生 phone control | 手机自动化协议契约 |
| `protocols/sensor-event-protocol.md` | sensor | 多端与硬件传感器事件协议（含 ambient） |
| `quality/testing-and-dev.md` | 测试/开发 | 本地调试、构建、测试覆盖和安装方式 |
| `known-issues.md` | 全局 | 只保留可证未解决的已知问题、风险和技术债（活文档） |

参考（非现役规范）：

- `reference/desktop-jsx/`：桌面端 React/JSX 视觉设计参考及其素材；仅供视觉比对，禁止将其中的组件结构、状态管理或实现逻辑复制到 Flutter/Android 源码（见 AGENTS.md）。
- 推送中继 Spike 已封存：spike 代码在 `spike/push_relay_ntfy/`，结论已沉淀到 `protocols/relay-publish-contract.md`；原结论文档已随 2026-12-04 整理移出当前树，git 历史可查。

相关外部项目：

- 后端核心：`PresenceKit` 仓库（通常与本仓库同级；旧名 Emerald-presence / qq-st-bot）
- 桌面客户端参考：`PresenceKit-desktop` 仓库（通常与本仓库同级）

维护约定：

- 改接口、字段、鉴权或轮询路径时，同步更新 `backend/integration.md` 和 `protocols/mobile-channel.md`。
- 跨仓接口、设置/观测或调用链变化时，同步更新后端 `PresenceKit/docs/contracts/three-repo/` 对应契约篇。
- 改 Android 权限、服务、悬浮窗、无障碍或锁屏逻辑时，同步更新 `android/native-capabilities.md`。
- 改 Flutter 页面/模块结构时，同步更新 `mobile/flutter-structure.md`。
- 新增或修改 Flutter 可见文案时，同步维护中英文 ARB；改变语言持久化契约时同步更新 `mobile/localization.md`。
- 发现未修问题，先记到 `known-issues.md`（只记可证未解决项；修复后删条）。
- 工单/验收/交付类过程记录不进 docs 现行区；完工后把仍生效的结论沉淀进对应现行篇，原文删除（git 历史可查）。

## 文档维护闭环

- Flutter 状态/页面边界：同步 `mobile/flutter-structure.md`。
- Android 权限、原生服务、MethodChannel：同步 `android/native-capabilities.md`；当前通道名是 `presence_mobile/settings`，`yexuan_memery` 仅为历史 prefs 名。
- HTTP、鉴权、轮询、owner/token/origin：同步 `backend/integration.md` 与 `protocols/mobile-channel.md`。
- relay signal-only 与补偿：同步 `protocols/relay-publish-contract.md` 和 `mobile/background-notification-design.md`。
- sensor 字段与隐私边界：同步 `protocols/sensor-event-protocol.md` 与 Android 能力文档。
- 验证命令与环境故障：同步 `quality/testing-and-dev.md` 和 `known-issues.md`。
