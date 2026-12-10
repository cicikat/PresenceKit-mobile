# Flutter 结构

> 本篇是 Flutter 侧的现行结构说明：模块边界、状态所有权、生命周期与结构门禁。2026-12-03 的三仓拆分收尾（Phase 0–4）已把单体文件拆为 barrel + 领域子文件，本篇按拆分后的代码树重写；此前按日期追加的功能/施工记录（2026-09~11）已随 2026-12-04 文档整理移出当前树，git 历史可查，各功能的现行行为见对应主题篇（聊天投递见 `reliable-message-delivery.md`、生活记录见下表与 Android 能力篇、Dream 见 `dream-*.md`）。（财务自动记账已于 2026-12-10 工单 D 删除）

## 当前入口与模块边界

`lib/main.dart` 是薄入口，负责全局错误兜底、根 `MaterialApp` 和 `CompanionApp` 挂载。`part` / `part of` 已全部移除（结构门禁守卫）；`lib/` 下的 models、services、controllers、pages、widgets 都是独立 library，通过普通 `import` 建立编译器可检查的依赖边界。`lib/models/` 是叶子层，禁止 import controllers/widgets/pages/services（门禁守卫）。

| 路径 | 职责 |
|---|---|
| `lib/main.dart` | Flutter 入口、根主题、全局错误兜底 |
| `lib/models/` | 数据模型按域拆分（chat/activity/dream/garden_diary/life_record/theme/prefs 等）；`app_models.dart` 只剩 barrel 级兼容入口（门禁上限 10 行） |
| `lib/services/backend_client.dart` | 后端 HTTP 门面/barrel（门禁上限 318 行）；传输核心在 `services/api/backend_transport.dart`，领域 API 按域拆分：`chat_api.dart`、`dream_api.dart`、`activity_api.dart`、`settings_api.dart`、`studio_api.dart`、`memory_api.dart`（mixin 组合） |
| `lib/services/app_settings_store.dart` | legacy MethodChannel 兼容实现（barrel，上限 32 行）；实现按域在 `services/app_settings/`：`connection_settings.dart`、`appearance_settings.dart`、`capability_state_settings.dart` |
| `lib/services/` 其余 | `device_services.dart`（五个设备域门面）、`platform_settings_channel.dart`（共享 `presence_mobile/settings` 通道）、`life_records_service.dart`、`finance_service.dart`、`mobile_outbox_store.dart`、`mobile_realtime_socket.dart`、`network_status_service.dart` 等独立服务 |
| `lib/controllers/` | 领域控制器（connection/chat/device/dream/garden/diary/theme/locale/life_records/finance 等） |
| `lib/controllers/chat/` | ChatController 的协作者子文件：`chat_history.dart`、`chat_receive.dart`、`chat_outbox.dart`、`chat_dispatch.dart`、`chat_reveal.dart`、`chat_media.dart`、`chat_connection.dart`、`chat_runtime_state.dart`、`chat_turn_ordering.dart`；协作者不得反向 import 组合根 `chat_controller.dart`（门禁守卫） |
| `lib/pages/app_shell.dart` | 组合根（630 行，门禁上限 650）：DI、路由、生命周期、可信 origin 确认和跨域连接切换；协作者在 `lib/pages/shell/`（`shell_host.dart`、`route_view.dart`、`connection_dialogs.dart`、`session_actions.dart`、`settings_actions.dart`、`device_actions.dart`、`shell_system_ui.dart`），不得反向 import `app_shell.dart` |
| `lib/widgets/` | 场景页面与复用 UI；单体已拆为 barrel + 子目录：`widgets/chat/`（composer、him/you_message、chat_top_bar 等）、`widgets/capability/`（capability_sheet、diagnostics_cards 等）、`widgets/life_records/`（life_records_page、editor、thumbnail 等）；`chat_widgets.dart`、`capability_widgets.dart`、`life_records_widgets.dart` 只剩 barrel（门禁上限 6–10 行） |
| `lib/l10n/` | 中英文 ARB、生成的 `AppLocalizations` 和稳定值展示映射 |

Android 侧：Kotlin 按能力拆分（`MainActivity.kt`、`MobileNotificationService.kt` 等均受 650 行门禁）；财务原生在 `android/app/src/main/kotlin/com/presencekit/mobile/finance/`。详见 `../android/native-capabilities.md`。

## 结构门禁（test/flutter_structure_gate_test.dart）

- 通用上限 650 行：所有手写 Dart/Kotlin 文件（生成代码除外）；已拆单体以 barrel/聚合导出上限守住（见上表）。原超限的三个 widget 文件（settings_editor_widgets、theme_widgets、settings_widgets）均已拆分至通用上限内，其历史豁免已从门禁移除。
- `lib/` 下禁止 `part` / `part of` 回潮。
- `lib/models/` 不得 import 上层（controllers/widgets/pages/services）。
- `lib/widgets/` 不得直接 import `services/backend_client.dart`，必须经 controller。
- chat/shell 协作者不得 import 各自组合根。
- `test/app_shell_structure_test.dart` 另守 app_shell 的会话启动顺序（先 `loadPromptAssets()` 再 `_startBackendSync()`）与 650 行上限。

## 状态所有权

不新建平行 theme / profile-status / connection / device 状态源。现有所有权：

| 对象 | 拥有 | 不拥有 |
|---|---|---|
| `ThemeController` | 日夜模式、预设、mods、导出 | 聊天/梦境背景字节、字体、角色资料 |
| `PersonalizationController` | 本机用户名/签名/头像/字体/界面字号 | 角色备注名、角色头像槽 |
| `ProfileStatusController` | 活动/心情快照及过期标记 | 角色切换、本机资料 |
| `ConnectionController` | 节点、token、owner、可信 origin、中继、BackendClient | 安全确认对话框 |
| `DeviceController` | 锁屏/购物/悬浮窗/无障碍、前台屏幕与传感器 Timer、身份失效 | 后台通知开关、能力页快照；不拥有 native 后台采集 |
| `ProfileAppearanceController` | 本机会话角色（origin+owner）、角色备注名/头像、prompt assets（代际守卫）、聊天与梦境背景、外观 prefs | 主题预设、用户字体；不写服务器 active 作为本机切换 |
| `CapabilitySettingsController` | 后台通知/表情/语音开关、能力页只读快照 | 设备 Timer、权限请求执行 |
| `AttachmentCoordinator` | 选文件、类型/大小校验、预览名 | 实际上传与气泡发送 |
| `ChatController`（+ `controllers/chat/` 协作者） | 历史加载/分页、发送队列、附件回复、去重、前台 mobile poll、ack、聊天滚动与 reveal | 领域外状态；`ChatSessionCoordinator` 记录 hydration、send/reveal、history read 与 connection generation 四组可并行维度 |
| `app_shell.dart` | DI、路由、生命周期、可信 HTTP origin 确认、跨域连接切换 | 领域 Timer、角色资料槽、能力标志 |

组合根仍弹出 Token/节点/中继/裁剪/附言对话框，不把安全授权迁到无 UI 的隐式执行路径。凭据写入 persist-first；token/owner/节点变更由 `_invalidateIdentity` 转发各 controller，AppShell 不逐字段清领域状态。本机会话角色切换（非服务器 active）后由组合根清空日记/花园、隔离 Dream 本地展示（不 POST exit）并 `resetForConnectionChange`。`ProfileAppearanceController` 发现 `session_scope=v1` 并 bind `POST /v1/sessions`；ChatController / 日历 / 上传 / 历史 / 媒体 / 思考带 `X-Presence-Session`。本地 `SessionScope` 仍冻结 origin/owner/char/generation 供回包与媒体缓存校验。Dream 独立。

页面直接监听各自 controller：`ChatScene` 通过 `AnimatedBuilder` 监听 ChatController；`DreamPage`、`GardenPage`、`DiaryPage`、`LifeRecordsPage` 同理；app shell 不展开传递领域状态、加载标记和刷新回调。controller 通过构造注入获取 BackendClient、token getter 和设备门面，不反向依赖 app shell。

现实聊天草稿由 `ChatController` 的 `ChatDraftController` 协作者持有，输入框仅绑定对应编辑器。
草稿按节点、owner、凭据摘要、角色及 realm 分槽，传输 grant 续签不清空逻辑对话草稿；Dream 输入不共用现实编辑器。
切空间/生活等页面不销毁草稿，保留文字与选择位置，不恢复旧输入法 composing 范围。成功入发送队列后仅清理未再编辑的版本，
失败保留；离开组件取消录音，迟到转写仍受现有 VoiceInputScope 约束。仅在本次 App 生命周期保留，不落盘、不自动补发。

生活的记忆/日历/记录/日记/花园由 `LifeSectionShell` 持有统一顶栏，子页嵌入时不重复绘制标题栏，
搜索、刷新、月份、记录同步和编辑入口仍由原页面负责。子页单独使用时保留自己的标题；详情和编辑沿用原模态，
关闭后仍在生活。子页系统返回先到生活记忆，再按外层路由返回。内容按节点/owner/角色/页面建立 PageStorage 键，
滚动不移动顶栏；大字窄屏不足以容纳完整标签时顶栏可横向滚动，并保持当前项可见。普通花园摘要与卡片共用滚动容器，
卡片高度随字体缩放，避免新增常驻栏挤压内容。参考布局顶栏复用 ChatConnectionAvatar，不另放易溢出的连接文字行。

连接状态呈现：五种聊天布局共用 `ChatConnectionAvatar`，头像右下角红绿点直接读 `mobileActive && mobileError == null`（绿 = mobile channel 已激活且当前无收件错误），点击头像进入投递详情；顶栏不另放状态文字或浮块（原工单 51，现行行为）。

## 生活记录状态模型

三组状态分开推导，不合成一个 Dart/Kotlin enum。`LOCAL_PENDING` 等只作概念映射，存储仍用 `queued` / `retry` / `conflict` / `rejected` / `failed`。

| 维度 | 权威 | 取值 | 展示 |
|---|---|---|---|
| 操作 | `operations.state` | queued、retry、conflict、rejected、failed | 有待办时优先于识别文案：排队 / 冲突 / 拒绝 |
| 记录同步 | `revision`、`local_deleted`、是否仍有 `local_operations` | 未发送 revision=0；ack 或无 pending 的 merge 可推进 revision；tombstone 为 `local_deleted` | 删除中 / 已存本机 |
| 后端识别 | 记录 body `recognition_status` | pending、processing、ready、failed；客户端不可写 | 仅无 pending 时显示识别中 / 已识别 / 识别失败 |

`LifeRecord` 映射：`pending`=有 local_operations，`conflict`=state==conflict，`failed`=failed|rejected，`deleted`=`local_deleted`，`recognition`=`recognition_status`。冲突卡片只提供「采用电脑版本」；取消或未确认不得调用 `acceptServer`，也不得用 query/merge 丢本地意图。keep-local 合并入口仍为 open，见 known-issues。手机只读 `/life-records/observability` 与 capabilities 的 enabled/effective，不新增管理开关。原生队列与同步细节见 `../android/native-capabilities.md`。

## 布局与外观

`DailyLayout` 提供经典、书信（A）、粉色梦核（E）、黑粉夜航（F）与微信风格五套日常界面；`DreamLayout` 独立提供经典/月夜剧场，流体外观（theatre/orbit，`dream_flow.frag` 原生 Shader）见 `dream-flow-appearance.md`。布局选择、日夜配色与个性化分别保留，升级默认经典。`ThemeController` 通过既有主题 JSON 保存布局与每套日夜颜色，旧主题格式兼容；颜色导入只导入颜色资产。参考排版（衬线体、刊头字体、字号/行高口径）由 `reference_typography` 与 `LetterFlowText` 实现，字体来源与许可见 `assets/fonts/README.md`。所有布局保留原鉴权、历史/轮询、附件、引用、重试、梦境退出与通知协议。

聊天呈现细则：正文左对齐的思考旁白（`ReasoningController`/`reasoning_widgets.dart`，底面不透明度 `reasoningOpacity` 可调）；`showChatTime`（默认 true）控制消息头时间显示；图片预览最大 126×170，点开看原图；`BottomSystemInset` 按 `MediaQuery.padding.bottom` 占位；下拉刷新无条件重读最新聊天历史再执行 mobile catch-up。Inline 字效（hl/big/sm）由 `models/inline_display.dart` 解析、`/widgets/inline_display_text.dart` 渲染，契约见 [mobile-channel.md](../protocols/mobile-channel.md)。

## 生命周期

启动后：

1. 并行恢复 ConnectionController、DeviceController、ProfileAppearanceController 与 CapabilitySettingsController。
2. token 存在时启动 ChatController、GardenController 和 mobile channel 激活。
3. ChatController 每 5 秒触发前台检查；原生后台服务运行时跳过，实际 poll 使用 25 秒长轮询并防重入。
4. DeviceController 仅在 restore 完成且 Flutter 前台（resumed/inactive）时，每 45 秒推送一次允许的屏幕上下文、每 30 分钟上报一次电量/步数。hidden/paused/detached 停 Dart Timer；native 后台屏幕上传仍由 `MobileNotificationService` 在通知开关开启时承担。
5. app 暂停/隐藏时停止前台 chat poll 与生活记录周期同步；恢复时重新激活。inactive 不视为后台退出，避免权限弹窗打断采集。

## 当前结构债

新增领域功能必须进入现有 controller 或新建 controller/widget，不得把领域字段、Timer 或成组业务方法加回 app shell 或组合根。`lib/widgets/chat/composer.dart`（689 行）超通用上限且无豁免，为既有不一致，待后续拆分时处理。

设置与主题 widget 的现行拆分：`theme_widgets.dart` 只剩聚合导出，实现在 `theme_preset_manager.dart`、`theme_color_editor.dart`、`free_color_picker.dart` 与共享件 `theme_sheet_parts.dart`；`settings_widgets.dart` 的 `SettingsPage` 是组合根，外观与梦境两个展示区分别在 `settings_appearance_section.dart`、`settings_dream_section.dart`，状态仍归调用方；通用控件（SettingsRow、PromptOptionChips、AttachSheet）在 `settings_editor_controls.dart`，由 `settings_editor_widgets.dart`（头像裁剪与聊天背景编辑器）re-export。

Shell 协作者依赖面：`shell_host.dart` 的宿主契约按协作者真实依赖拆为 `ShellCoreHost` 与 Connection/Device/Session/Settings/Vault/Route 六个领域窄接口，协作者只依赖自己用到的接口。`ShellRouteView` 是 `StudioController`、`MemoryController` 与 `CapabilityStatusController` 的唯一所有者：懒创建、复用，并在 `dispose()` 时幂等释放（不为释放而实例化）。

## 验证

常用门禁为 `flutter analyze`、`flutter test`、`flutter build apk --debug --flavor dev`。本机若在测试套件启动前出现 `HttpException: Connection closed before full header was received` 且目标为随机 `127.0.0.1` 端口，应记录为 Flutter tester 回环环境故障；不能据此把断言标成通过。
