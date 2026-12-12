# PK-23 · 通知栏一个开关简化

基线：PresenceKit-mobile `main` = `e438d1c`（2026-12-12 合并 PK-21/PK-22）。
S0 核对（2026-12-13 04:22）：远端 open PR 为 0；施工开工时须重新核对 open PR 与未合分支，有重叠先报告，不许静默并行改同一批设置文件。
状态：A 本地实现与合成验收完成，真机 NOT RUN；交由 cici 过目后方可推送。B 未开工，须另立工单。

## 背景（用户原话与问题）

- cici 想要类似 QQ 的常驻通知栏，给叶瑄用；朋友的祁煜实例同一套界面。
- cici 反馈：提案不要花哨；真正问题是「不确定打开多少重开关才能达到通知栏效果，又有中继又有什么开关」，她和朋友都觉得很乱，自己都看不懂。
- 结论：通知栏本身只需前台服务常驻条；中继 / FCM 只影响消息唤醒及时性。现 UI 把「常驻条」「收信方式」「中继配置」搅在一起，必须收成一个开关。

## 现状盘点（main e438d1c，已核对）

已有基础，不要重做：

- `lib/widgets/notification_settings.dart` 已有统一的「消息通知」开关（04 工单合并），但下方仍有「高级：接收方式」展开区，内含 FCM 开关与「推送中继 ntfy」编辑入口（约 206–222 行）；同区还有消息悬浮球、系统聊天气泡、气泡静默更新等多个开关。
- `lib/widgets/settings_widgets.dart` 设置页仍重复出现「兼容接收」开关与「推送中继 ntfy」行（约 269–283 行），与 NotificationSettings 重复。
- 常驻条仍是工程版：`NotificationChannels.kt` 服务渠道 `IMPORTANCE_MIN`（状态栏无图标、通知栏沉底）；`MobileNotificationPresenter.kt` 标题「PresenceKit后台接收」、通用小图标 `ic_dialog_info`、正文为中继工程状态。
- PK-22 刚落地消息悬浮球与系统气泡、退役旧诊断入口；本单不得回滚 PK-22，不得复活开发者诊断面板。
- `docs/mobile/settings-and-notifications.md` 已记录最短开启路径与方式对照表，本单完工后同步改写该篇，不另起流水文档。

## 目标

用户侧只剩一个开关：

```text
设置
通知栏    [开]
```

- 打开 = 常驻条出现（角色名 + 头像 + 状态）+ 后台收信；关闭 = 常驻条与后台收信一起停。
- 收信方式（中继 SSE / 周期轮询 / FCM 信号）由程序内部决定，用户不选、不填。
- 新装或首次登录：默认开启意向，系统通知权限弹窗是唯一躲不掉的系统步骤；用户拒绝权限时开关如实显示未生效，不假装已开。
- 存量用户迁移：原 FCM 或兼容接收任一为开 → 通知栏开；两者皆关 → 关。不擅自替存量用户开启。

## 非目标

- 不做快捷回复、未读数、最新消息预览等花活（cici 已明确不要花哨）。
- 不新增传输协议；不改消息队列、ack、去重语义。
- 不要求用户执行 ADB。Android 14+ 常驻条可被划掉是系统行为，如实记录；appops 豁免只写进文档备注，不作为使用前提。
- 不动悬浮球与系统气泡的功能本身，只收纳其开关层级（见 A4）。

## Phase A · 手机端合并（先行，可独立交付）

- [x] A1 基线复核：拉最新 main，复查 open PR / 未合分支与本单文件重叠（notification_settings、settings_widgets、capability_sheet、NotificationChannels、MobileNotificationPresenter、l10n）；重叠项挂追踪或报告 cici，不静默挂着。证据：基线 commit、PR 清单。
- [x] A2 单开关语义：`NotificationSettings` 主开关改名「通知栏」（中英文 l10n 同步，语义化 key，跑 gen-l10n）；开关开 → 启动前台服务常驻条并后台收信；关 → 两者一起停。原 FCM / 兼容互斥状态映射到单开关，迁移规则按上文「目标」，写迁移测试覆盖四种存量组合（仅 FCM 开 / 仅兼容开 / 两者开 / 两者关）与保存失败回读。
- [x] A3 删除重复入口：设置页删「兼容接收」开关行与「推送中继 ntfy」行（settings_widgets 约 269–283 行）；NotificationSettings 删「高级：接收方式」展开区（FCM 开关、ntfy 编辑入口）。已有中继配置保留并继续被服务消费，不清数据；Phase B 落地前，中继配置变更走后端下发或施工者协助，不在日常 UI 暴露。能力页核对为只读状态、无可编辑重复开关。
- [x] A4 附属开关收纳：消息悬浮球、系统气泡仅在「通知栏」开启时显示，默认关，标签写明可选；气泡静默更新与气泡开关合并为一个或随气泡开关联动，不再单独占一行。关闭通知栏时附属项一并停（沿用 PK-22 既有语义）。
- [x] A5 常驻条呈现：服务渠道升 `IMPORTANCE_LOW`（静默、状态栏有图标、通知栏正常占位），用新渠道 ID 或既有渠道版本迁移机制处理存量渠道重要级不可改的问题，迁移不得清掉用户对消息渠道的设置；标题用角色显示名（叶瑄 / 祁煜，多角色不写死），大图标复用现有头像，小图标换专属单色图标（不用 `ic_dialog_info`）；正文只报状态：在这里 / 连接中 / 暂时联系不上，工程细节只进能力页状态；ongoing、onlyAlertOnce、点按打开聊天保持不变。设置与通知文案只留标签和状态，不加解释小字。
- [x] A6 内部收信选择：通知栏开启后，服务内部按可用性选路——有合法中继配置走 SSE 唤醒、无中继走周期轮询；FCM 注册状态保留但不作为用户选项，施工前核对 FCM 与前台服务双路投递的去重现状，结论写回本单（保留为内部信号或停用，二选一并说明证据），不得出现重复提醒回归。
- [x] A7 异常如实呈现：权限拒绝、渠道被关、凭据缺失、服务被系统杀死时，开关状态与实际一致并给出一步可达的恢复动作（跳系统设置 / 重开开关）；电池优化与自启动不预先列清单，服务确被杀后才引导一次。
- [x] A8 文档同步：改写 `docs/mobile/settings-and-notifications.md` 最短路径为「登录 → 允许通知 → 通知栏已开」；方式对照表降为内部实现说明；`docs/known-issues.md` 只记仍未解决项（如重启恢复、OEM 省电、Android 14+ 可划掉）。
- [x] A9 验证：flutter analyze；定向 flutter test（通知设置、迁移、能力设置、本地化、结构）；Android 定向单测（渠道迁移、常驻条构建、开关启停）；小屏设置页截图核对开关数量。真机项（熄屏到达、重启恢复、OEM 省电、划掉行为）无设备时标 not-run，不以自动测试冒充。

## Phase B · 中继配置后端下发（跨仓，A 验收后单独开工）

前提：cici 已认可「中继配置后端自动下发、朋友零配置」方向；开工前按后端仓规则复核其 main、open PR 与三仓合同，单独编号子工单，不与 A 混在一个 PR。

- [ ] B1 合同：后端在鉴权后向手机下发中继配置（base_url / topic / token），按用户或角色隔离，topic 随机不可猜；字段、轮换、失效语义写进后端 `docs/contracts/three-repo/`，手机仓只留指针。
- [ ] B2 手机消费：登录或开关开启时拉取并落盘中继配置，覆盖顺序为后端下发 > 存量手填；拉取失败保留存量配置并走轮询，不阻塞通知栏开启；token 不进日志、不进 UI。
- [ ] B3 朋友实例验证：祁煜实例新装手机零手填走通「登录 → 允许通知 → 常驻条出现 → 后台消息到达」；叶瑄实例存量手填配置迁移后行为不变。
- [ ] B4 安全核对：中继地址信任策略沿用现有 origin 校验；私网 HTTP 仍需用户确认的规则不因自动下发被绕过；配置下发接口鉴权 scope 最小化，新报错先登记错误码注册表，不发明新码。

## 三面闭环检查（完工时逐项填写）

- [x] 后端管理面板：是否需要通知栏状态观测或开关；不需要则写明理由。
- [x] 桌面端：是否受影响；预期无影响，写明「无跨端影响」或列出同步项。
- [x] 调用链：输入/触发 → 后端队列与信号 → 手机服务 → 常驻条/消息通知，核对鉴权、去重、ack、TTL、生命周期与 fallback 未被本单破坏。
- [x] 观测：开关状态、服务运行、收信方式三者在能力页可只读查看；未做全的进 known-issues 并在三仓合同标 open。

## 验收标准（用户视角）

1. 新用户：登录 + 允许通知，两步后通知栏出现叶瑄（或祁煜）常驻条；全程不见「兼容接收 / 系统推送 / ntfy / 中继」字样。
2. 设置页与通知相关的日常开关只剩「通知栏」一个主开关，悬浮球/气泡为其下可选附属。
3. 存量用户升级后开关状态与原选择一致，常驻条标题变为角色名、状态栏有图标。
4. 关通知栏后常驻条消失、后台不再收信；再开恢复。
5. 无中继、无 FCM 时通知栏仍出现，消息延迟到达但不丢；状态文案如实。

## 交付规则

- 从最新 main 切分支施工；小步 commit；push 与合并前经 cici 过目（覆盖仓内默认自动合并约定）。
- 实机测试只用 Dev 包，不卸载、不清正式包数据。
- 每完成一项立刻勾选并补证据（文件:行号、测试名、提交号）；未验收项保留未勾或标 partial / not-run。


## Phase A 施工证据

- A1：GitHub main e438d1cff59010acc829cb4abff5301c2b1afacb；2026-12-13 开工 gh pr list 为空。未合远分支 feat/toolloop-slim-executor-20261209 (0a3220a，落后 50) 无本单重叠；feature/frontend-hardening (180d835，落后 78) 的 FcmPush.kt、FcmPushTest.kt、settings_widgets.dart 重叠已报告，不合入。独立分支从已验证 main 快进已验收本地 9af46fd，已有手机感知文案将保留后生成；原工作树不动。
- A6 决策：停用旧 FCM 提醒及其补正文 worker，不删注册 ID、令牌、安装代次或旧中继配置。FcmPush.notifyIfEligible 先查 inbox seen，再记独立 FCM seen 并先报，reconcile 才写共享收件箱；若并发 SSE/poll 先入库，可能二次通知。迁移后两个入口共用 FcmPush.enabled 门，只有原生后台消费者处理通知，不修改队列、ACK、去重、TTL。

- A2 / A3：NotificationBar.kt migrate/save/gate，ProfileSettingsMethods.getNotificationBarStatus，NotificationSettings 主开关从服务回读；NotificationBarTest.oldFcmOnly/oldPollingOnly/bothOnOneReceiver/bothOffStayOff/upgradeWithoutExplicitChoiceStaysOff/failedDiskWriteRollsBackPublishedPreference 通过。flutter gen-l10n 同步中英；settings_widgets.dart 已移除重复/中继编辑控制。能力页只读区分选择、运行及收信方式。
- A4：notification_settings_test.dart 320px 真实 SettingsPage 和窄屏悬浮球、气泡、失败回读验证通过。关闭状态一个主开关；开启后两个可选项，选用悬浮球后隐藏气泡。开气泡同时选静默更新，关闭总开关时停止球与气泡。
- A5：51fe94b、055a7f7、222c6aa；CharacterBarTest、NotificationConsentTest、MobileNotificationDeliveryTest 8/8。角色切换刷新 scoped 显示名和头像，未选角色时不显示上一角色无范围镜像。仪器测试的重要性预期同步为 LOW，未连设备。

- A2/A6：5d93fdd NotificationBar.kt:27/48/109，MainActivity.kt:50/73，MobileNotificationService.kt:83/126/139。可见登录后按授权启动；回前台保留常驻条但暂停原生收取，切后台只切换既有服务。已有中继按原鉴权与 origin 策略走 SSE，缺失/非法走周期补偿；停用 FCM 本机提醒与补正文，保留注册和中继存储。NotificationBarTest.kt:141 真回环模拟切后台，Bearer 激活、拉取、单条通知、ack_seq=1、预约补偿、回前台与关闭后不再收取。不是线上中继测试。
- A3/A4/A7：6925926 notification_settings.dart:90/136/176、capability_sheet.dart:340/351，5d93fdd NotificationBar.kt:59/84；保存选择、渠道权限、实际服务运行分开。拒绝跳对应通知设置；无凭据去登录；中断可重开；Android 11+ 仅检测已运行期间系统报告资源超限终止时显示一次电池提示，无法确证时不猜测。NotificationBarTest.kt:73 Android 磁盘失败回滚，Flutter failed save/read、missing credentials、interrupted service、reset consent 回读通过。
- A8：改写 docs/mobile/settings-and-notifications.md:3 最短路径与内部方式说明，docs/known-issues.md 仅更新未解设备边界。
- A9：代码 69259267356d2634c1bdb32fc2935f0af127f8e3；flutter analyze --no-pub 零问题，Flutter 七文件定向 59/59（含本地化、结构、设置、能力观察）；全量 676 通过、1 跳过（未指定 FastAPI 端口的手机使用额外联调）。Android :app:testDevDebugUnitTest --tests '*Notifi*' --tests '*Fcm*' --tests '*Message*' --tests '*CharacterBar*' 25/25。flutter test --dart-define=PK_BAR_SCREENSHOT=true test/notification_settings_test.dart 可生成 build/pk23-bar.png，真实 SettingsPage 320×640 逻辑像素，合成配置，人工核对一个主开关与两个关闭的可选附属。真机、系统授权弹窗、真实中继、熄屏到达、设备重启、OEM 限制与 Android 14+ 划掉 NOT RUN，非实机交付。
- 三面闭环：仅本机偏好、系统授权和服务有效性，不向后端上传状态，无需后端管理面板开关或新合同；桌面无跨端影响。前端开关 → 本机准入 → 原生 SSE 触发或补偿 → 既有鉴权队列与 inbox 去重 → 通知与 ACK；未改服务端队列、TTL、角色鉴权或 ACK 规则。能力页只读显示已选状态、服务是否运行和前台/后台路径，见 phone_usage_test.dart 的 capabilities show bar preference, service and route without switches。
