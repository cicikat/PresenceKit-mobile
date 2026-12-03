# Mobile Frontend Debt Audit (FE0)

审计基准：`11101bf`（2026-12-03）；初始工作树干净。行数按仓库当前文件实际行数统计，含空行与注释。仅审计移动仓库，不声称审计 Desktop 或后端。

## 明确债务及处置清单

| 文件 / 行数 | 当前职责与问题 | 建议拆出职责 / 新模块位置 | 原调用方与兼容 | 回归测试 | 例外 |
|---|---|---|---|---|---|
| `lib/widgets/settings_editor_widgets.dart` / 1013 | 同一文件含头像裁剪（`AvatarCropDialog`）、聊天背景编辑器、主题调色板编辑器（`ThemePaletteSheet`及私有预览/颜色控件）、通用设置行、提示选项与附件选择；多编辑流程耦合并超过650行。 | 头像裁剪+背景编辑到 `lib/widgets/settings/editors/avatar_crop_dialog.dart`、`chat_background_editor.dart`；调色板编辑到 `lib/widgets/theme/theme_palette_sheet.dart`；通用设置行、提示选项、附件选择到 `lib/widgets/settings/settings_shared_widgets.dart`；旧路径保留导出 barrel。 | `SettingsPage`、对话/资料设置 UI 及其他旧 import 继续从 `settings_editor_widgets.dart` 引入原公开名称和参数。 | 原有 widget/layout tests；补充编辑器 API/布局与设置共用组件结构回归，执行既有全套 Flutter tests。 | 不允许继续超限；拆分后各业务模块遵守650行通用上限，无例外。 |
| `lib/widgets/theme_widgets.dart` / 837 | 主题预设管理、主题色编辑、自由色盘与预览、新预设弹窗、颜色控件混杂。主题状态由 `ThemeController` 暴露，Widget 通过 controller 操作；须确认拆分不产生 Widget 本地第二状态源。 | 预设管理与导入导出放 `lib/widgets/theme/theme_preset_manager.dart`；颜色编辑/自由色盘/预览放 `lib/widgets/theme/theme_color_editor.dart`；必要共用展示放 `lib/widgets/theme/theme_shared_widgets.dart`；旧文件导出兼容。 | settings 页面及外部旧 import 继续使用相同公开 widget/构造参数。 | `theme_controller_test.dart`、`theme_json_import_test.dart` 与新增组件构造/API及 controller 状态唯一性检查。 | 不允许继续超限；主题数据唯一由 `ThemeController` 拥有。 |
| `lib/widgets/settings_widgets.dart` / 815 | `SettingsPage` 承担布局组合并直接组合多个设置功能区域；另有 `_SettingsModule`。需要检查是否有重复设置状态、后端直连，确保持久化通过既有 controller/service。 | 页面组合留在 `settings_widgets.dart`；将高内聚设置区域按现有服务边界移至 `lib/widgets/settings/` 下独立模块；不得新建另一状态源或搬入 AppShell 责任。 | 公开 `SettingsPage` API 与旧 import 保留；页面继续组装，原区域维持 controller/service 调用路径。 | 设置布局/交互既有 `widget_test.dart`、screen/phone ambient settings tests；新增设置依赖边界与区域构造回归。 | 不允许超限，不能通过放宽门禁保留。 |
| `lib/widgets/conversation_calendar_widgets.dart` / 459 | 单一日历展示模块，低于650行且职责集中；本次候选门禁中旧配置 ceiling 650，不是实测超限。 | 暂不拆；避免低内聚碎片化。 | 当前 calendar 页面调用方不变。 | `conversation_calendar_test.dart`。 | 无超限例外；当前可维持。 |

## 其他结构与依赖核查

- 普通 Dart/Kotlin 源文件行数实测：上述三项是仅有超过650行的手写业务源；最大非目标业务文件为 `lib/widgets/capability/diagnostics_cards.dart` 637 行。`lib/l10n/generated/` 的三份生成语言文件（6007/3335/3167行）是纯生成数据，按结构门禁排除，不视为业务模块或新增豁免。Android Kotlin 业务源均低于650行；已完成的 `MainActivity.kt`、`MobileNotificationService.kt` 不重拆。
- `test/flutter_structure_gate_test.dart` 中有三个超限 Widget 精确 ceiling（1013、837、815），以及对生成 Dart 的排除；前三项必须在拆分后删除豁免。`conversation_calendar_widgets.dart` ceiling 650 没有造成实际越限，不需要新增例外。
- `lib/models/` 上层依赖、widgets 直接导入 `BackendClient`、`part/part of`、Controller collaborator 导入 Chat/AppShell composition root 当前由现有结构测试检查。审计阶段未发现上述既有门禁中列明的违规；还需用强化后的测试持续覆盖新增违规。
- 组合根 `AppShell`（630行）与 `ChatController`（611行）仍作为组合根/显式协作者状态接口，均未超650上限；不按旧工单名单重拆。Controller及新协作者的状态所有权不迁移。
- 三个遗留 Widget 文件当前代码中未见 `BackendClient` 导入（由全局 Widget 禁止导入门禁检查）；本次整理不得引入。Settings 页面是否持有局部表单/临时 UI 状态须保留为交互状态，持久化状态继续通过正式 controller/service。
- `part` / `part of` 为结构禁令；当前扫描未发现目标范围违规。未确认存在跨页面直接调用私有实现，避免无证据扩大重构。
- 重要状态迁移当前覆盖：ThemeController 与主题 JSON 导入有测试；Chat、Outbox、身份与 session 切换、Dream、生活记录、设备权限及 MethodChannel 均有对应测试。Settings 的持久化端到端/UI自动化覆盖存在缺口，建议按功能矩阵记录真实设备验收；不宣称自动化覆盖完整。
- 原生 JVM 当前 CI 仅显式挑选 `FinanceTest`，而 `android/app/src/test/` 还存在 AmbientSensors、BackendSecurityPolicy、CredentialMigration、FcmPush、LifeRecords、MobileDeliveryStateStore、MobileNetworkObserver、MobileNotificationDelivery、MobilePullRecovery、SettingsChannelDelivery 等 JVM 测试。CI 应运行完整 `testDevDebugUnitTest`；独立 `financeContract` source set仍可由对应契约任务明确运行。

## 执行顺序

1. 删除目标三文件 ceiling，先拆职责并保持 barrel API。
2. 强化结构门禁、Dart analyzer 和功能地图路径检查。
3. 增补产品功能地图与测试矩阵、更新 CI 和文档。
4. 执行可用环境验证；如宿主 SDK/Android SDK 缺失，准确记录失败原因，不报告为通过。

## FE2 implementation snapshot

After the audit, implementation is organized as follows: `settings_editor_widgets.dart` is a 4-line compatibility export; extracted `image_editors.dart` (avatar crop/background editor), `settings_shared_widgets.dart` (shared rows/options/attachment sheet), and `theme/palette_editor.dart` (palette editor); `theme_widgets.dart` is a 3-line compatibility export to `theme_management.dart` and `theme_color_editor.dart`. `settings_widgets.dart` dropped from 815 to 637 lines by extracting the Dream foldout into `settings/dream_settings_section.dart` (233 lines). All handwritten Dart/Kotlin business sources are currently at or below 650 lines; generated localization data remains excluded as generated data. Legacy widget constructors remain public through the barrels. Theme preset data remains in the injected `ThemeController`; page state and persistence callbacks remain unchanged. New regression coverage is in `test/settings_theme_split_contract_test.dart`; existing theme JSON/controller tests and `test/method_channel_contract_test.dart` remain in place. Runtime Flutter validation is blocked in this sandbox by missing Flutter/Dart SDK; see `docs/quality/test-matrix.md` for exact attempted commands and causes.


## 当前验证更新（2026-12-03；覆盖上方拆分快照的“SDK 缺失”记录）

Flutter 3.32.0 / Dart 3.8.0 已在临时 sandbox 目录安装；13 个本轮变更 Dart 文件格式检查通过，按完整 `analysis_options.yaml` 执行 `flutter analyze` 为 0 issues；全量 Flutter tests 529 项通过。`settings_editor_widgets.dart` 与 `theme_widgets.dart` 保持旧 import/public Widget 的导出 barrel；跨 Dart library 的共享 `SettingsModule` 是公开类型，设置持久化仍走原 controller/service，主题数据仍由 `ThemeController` 唯一持有。

严格规则开启后，全仓 `flutter analyze --no-pub` 当前报告 245 条既有诊断（3 errors、51 warnings、191 infos），所以不能称全仓分析为零问题。没有关闭或降级规则；CI 对变更 Dart 文件要求 analyzer 零诊断，并运行 `scripts/check-dart-analysis-baseline.py` 比较完整分析的 severity/rule 数量，阻止历史诊断继续增长。当前变更文件干净，且全仓基线回归检查通过。对应完整记录见 `docs/quality/test-matrix.md`。

本 sandbox 没有 Android SDK（`flutter doctor -v` 明确报告 Unable to locate Android SDK），故 Gradle/JVM、ktlint、emulator instrumentation 和 Dev APK 未在本地执行；不得将其记作通过。workflow 已为 `feature/**` 增加普通 CI 与 API 35 emulator workflow push 触发。Branch Protection/Required Status Checks 仍未配置，需仓库管理员处理。
