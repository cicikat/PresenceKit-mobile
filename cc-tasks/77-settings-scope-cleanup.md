# 77 系统设置瘦身与能力控制面归位

> 状态：`observe`（手机端实现及回归已完成，真机与真实后端联调未运行）
> 优先级：`medium`
> 依赖：无（撤下 `SettingsDreamSection` 玩法参数一项需在 `74-dream-modes-entry.md` 接好入梦准备区后收尾，其余项可立即独立施工）
> 并行关系：可与 74、75、76 并行施工
> 范围：`Emerald-mobile` Flutter 端（不修改后端接口与管理面板）

## 背景与目标

对照 `AGENTS.md` 能力控制面边界与后端 [settings-scope-matrix.md](file:///d:/ai/Emerald-presence/docs/contracts/three-repo/settings-scope-matrix.md)，手机端 `SettingsPage` 目前混入了偏全局运维/提示词工程的配置项：

1. `ModelRoutingSettings` 在手机端可以直接 `PUT /settings/model-routing` 修改**全局** `active_routing`，影响桌面、手机与所有通道。
2. `SettingsDreamSection` 里包含 `jailbreakPresets`（破限预设多选）与 `enableDreamLorebook`（梦境世界书开关），属于提示词/作者侧调参；而其余四项（`world_layer`、`memory_access`、`boundary_level`、`lucid_mode`）是「下一场梦」玩法选择，更适合放在梦境页入梦准备区（工单 74）。

本单对手机端「系统设置」做一次清晰的边界收口，只保留**本机偏好、设备权限与连接配置**。

## 决策方案（默认推荐，无跨端破坏）

| 配置项 | 处理方式 | 理由 |
|---|---|---|
| `ModelRoutingSettings`（全局模型路由） | 改为**只读展示当前方案** + 一句简短提示「如需切换请前往电脑管理面板」（去掉下拉切换与 `PUT` 调用） | 不删后端接口，保留手机端可见性，同时消除误改全局路由风险 |
| `jailbreakPresets`、`enableDreamLorebook` | 从手机 UI **移除**（交由后端管理面板维护，不新增 `scenario_injection_mode` 控件） | 提示词/作者侧底层参数，不适合日常手机端设置页 |
| `world_layer`、`memory_access`、`boundary_level`、`lucid_mode` | 迁入工单 74 的入梦准备区后，从 `SettingsPage` **撤下 `SettingsDreamSection`** | 「下一场梦」开局参数，就近配置更自然 |
| 节点/Token/`ownerUserId`、语言、主题/布局/背景、表情包、语音自动播放、资料展示、通知与设备能力、本机屏幕观察开关 | **保留不动** | 属于手机本机偏好、设备授权意愿或当前连接状态 |

> 备注（仅记录，不在本单改鉴权）：密码保险箱入口在手机端是合理需求，但后端目前要求 `admin` scope，与手机优先使用 `mobile` scoped token 的建议存在张力，后续在鉴权演进中单独评估。

## 任务清单

### M1：全局模型路由改为只读
- [x] 修改 `lib/widgets/model_routing_settings.dart`：移除下拉框写入与 `activeRouting` `PUT` 逻辑，只保留 `GET /settings/model-routing` 只读展示当前激活方案名称与刷新按钮，附上日常语言提示（可在电脑管理面板切换）。
- [x] 保留 `backend_client.dart` / `settings_api.dart` 的 `modelRouting` 接口方法兼容既有底层测试 `test/model_routing_test.dart`，UI 层不再传 `activeRouting`。
- [x] 更新 `test/model_routing_widget_test.dart`：验证只读展示、无 `PUT` 写入、刷新同步与错误态降级；`test/model_routing_test.dart` 保持通过。

### M2：系统设置页移除作者侧与已迁出梦境项
- [x] 从 `lib/widgets/settings_widgets.dart` 与 `lib/pages/shell/settings_actions.dart` 撤下 `SettingsDreamSection` 引用与冗余透传回调（工单 74 已在扉页承接四项开局玩法参数）。
- [x] 确认 `jailbreakPresets` 与 `enableDreamLorebook` 不再在手机端 UI 暴露可编辑控件（模型/API 字段保留兼容）。
- [x] 维护 `app_zh.arb` / `app_en.arb`（新增 `modelRoutingReadOnlyHint`），执行 `flutter gen-l10n`。
- [x] 更新 `test/widget_test.dart`、`test/notification_settings_test.dart` 并回归 `test/settings_theme_split_contract_test.dart`。

### M3：文档与三面闭环核查
- [x] 三面闭环核查：后端管理面板本就持有模型路由切换与 Dream 破限/世界书配置；桌面端不受影响；无后端接口变更。
- [x] 更新 `docs/backend/integration.md` 首段模型路由说明为只读展示。
- [x] 更新 `docs/known-issues.md` 对应条目与密码保险箱 `admin` scope 备注。

## 预期涉及文件

- `lib/widgets/model_routing_settings.dart`
- `lib/widgets/settings_widgets.dart`
- `lib/widgets/settings_dream_section.dart`（视引用情况保留或移除并同步检查结构门禁）
- `lib/pages/app_shell.dart`（仅清理已移除的透传回调，不增加任何状态）
- `lib/l10n/app_zh.arb`、`lib/l10n/app_en.arb`
- `test/model_routing_test.dart`、`test/model_routing_widget_test.dart`、`test/settings_theme_split_contract_test.dart`
- `docs/backend/integration.md`、`docs/known-issues.md`

## 验收方式

- `flutter gen-l10n`、`flutter analyze` 通过。
- `model_routing_*` 与设置页回归测试通过。
- 手机端设置页只保留本机偏好/权限/连接项，不再能误改全局模型路由或破限/世界书底层开关。
- 既有 `app_shell.dart` 行数限制及结构门禁保持绿灯（只减不增）。

## 明确不在本单范围

- 后端管理面板改造、后端鉴权 scope 调整。
- 密码保险箱协议/鉴权改动。
- 通知、屏幕观察、主题、布局等既有本机设置的行为变更。
