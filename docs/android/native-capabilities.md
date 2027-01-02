# Android 原生能力


梦境描写底色（2026-09-13）：getAppearancePrefs/setAppearancePrefs 新增本机 `dreamDescriptionOpacity`，Float，0–1，默认 0.65。YxPrefs、AppSettingsStore、PlatformSettingsChannel 与 MainActivity 同步；无权限、服务或通知变更。

## Local tool receipt preference (2026-09-13)

getAppearancePrefs/setAppearancePrefs include Boolean showToolActivity, default true. YxPrefs, AppSettingsStore, PlatformSettingsChannel and MainActivity agree; the settings page reads/writes the existing yexuan_memery preference. No permission, service, execution or notification change. See [chat history and tools](../mobile/chat-history-and-tools.md).


角色备注名与头像按 `characterId` 分槽：`get/setProfileDisplayName`、`load/save/deleteProfileAvatar` 接受可选 characterId。缺省仍读写旧的全局键和 `profile_avatar.png`；有 id 时用 `profileDisplayName.{id}` 与 `profile_avatar_{id}.png`。首次读取把旧全局值迁到当时角色，之后互不影响。保存当前角色时同步一份到全局文件，供通知栏使用。

本机会话角色（2026-09-18）：`getSessionCharacterId` / `setSessionCharacterId` 按
`sessionCharacterId.{origin}|{owner}` 持久化本机 Reality 会话角色，与服务器 active 分离。
Delivery：`stashPendingMobileEnvelopes` 在共享 origin+owner cursor 下暂存其他角色 poll
条目；cursor 作用域不按角色拆分。后台通知标题优先信封 `char_id` 的
`profileDisplayName.{id}` / `profile_avatar_{id}.png`，无作用域时回落到
`cachedCharacterDisplayName` / `profile_avatar.png`。点击仍只写
`pendingOpenLatestMessage`，不切换本机会话、不改其他设备 active。

## 设备感知入口与常驻通知去重（原工单 49，现行行为）

设置 → 系统设置 → **设备感知与权限** 进入系统控制页：环境光、手机摆放、使用情况与电量保持可见；不可用、读取失败、硬件不支持和未知分别展示，读取失败可重试，返回前台重新读取。使用情况分享意愿与 OS grant 分开，未授权时提供系统设置入口；已开启但硬件不可用仍可撤销分享。普通能力检查只读，不放禁用开关。按需屏幕观察有 8 秒读取期限、失败重试与返回刷新；系统设置读取实际无障碍授权，不默认假设已授权。

原生 `activateRelayConsumer()` 的常驻通知渲染在服务内串行比较最后成功渲染文字，相同文字直接返回；重复 start 保留当前文字，销毁后拒绝迟到更新。复用 60 秒不可用阈值作为瞬断宽限，持续失效仍显示真实周期补偿状态。

## 工单 19：相册与图片保留（2026-09-12）

角色头像、用户头像、日/夜聊天背景、Dream 背景、聊天多图和生活记录相册导入统一复用原生图片选择入口：Android 13+ 使用系统 Photo Picker，旧版本使用 ACTION_PICK + MediaStore 图片集合。文字/字体/主题 JSON/PDF 文件导入不改为图片选择器。生活记录拍照及相机丢失数据恢复保留 image_picker；无新增权限或后台服务。

settings channel 的 get/saveChatAppearance 增加可选 nightBytes，bytes 继续表示日间背景。新版保存两个槽位，null 清除对应背景；旧调用不传 nightBytes 时不动夜间槽位。首次读取把旧背景复制到夜间一次，清除后不再次迁移。模糊与气泡透明度仍共用原设置，UI 分别展示两张背景预览。

LifeRecordsStore 上传 ack 后保留现有本机图片，merge/接受服务器版本保留图片引用；删除记录时清理。沿用 realm 隔离、待上传 100 MiB / 200 项上限（已同步图片与 rejected 不计入）、本地缓存 1 GiB LRU（只清已同步图）、operation_id/revision/ack 及前后台同步。snapshot 新增只读 local_images 数量/字节数/上限，显示于既有队列观测。聊天历史原图走 `GET /chat/media/{sha256}`，不经过生活记录 GC；未同步/冲突生活记录图不得按聊天缓存策略删除。旧版已删除图片及后端识别失败见 known-issues。

侧栏用户头像改用已有 image_picker 相册来源，读取用户选定图片，不使用通用文件选择器、不请求额外广泛存储权限。

appearance prefs 增加 `reasoningOpacity`，Float，0–1，默认 0.85；Dart 模型/存储、共享通道说明及 MainActivity 同步。无新增权限或服务。

本机外观通过 `localPresentationDirectory` 返回私有 `filesDir/presentation`，保存字体、用户头像及昵称/签名/字号选择；不上传。`exportThemeJson` 使用 ACTION_CREATE_DOCUMENT 系统保存器，用户选择保存位置，无存储权限新增；导入复用已有用户文件选择器，Dart 验证 JSON schema/完整颜色及 256 KiB 上限。字体最多 10 个，每个不超过 20 MiB。

外观 prefs 新增 Dream 三类字号与可空 ARGB 颜色；字号保存为 Float，颜色为 Long。默认跟随原主题色。没有新增权限、服务或上传路径。

## 生活记录的拍照与后台补传（2026-09-11）

- `image_picker` 调用系统相机/照片选择器，用户在预览页明确保存后才持久化并允许上传。不读取淘宝账号、cookie，不增加无障碍、悬浮窗或支付动作。图片仅接受 JPEG/PNG/WebP、单图 ≤10 MiB。
- 独立 channel `presence_mobile/life_records` 由 `LifeRecordsBridge` 注册，方法为 snapshot/save/delete/image/sync/query/observe/acceptServer；Dart `LifeRecordsService` 是唯一门面。不改 `presence_mobile/settings` 或 legacy prefs 契约。
- `LifeRecordsStore` 在 `noBackupFilesDir/life_records/` 保存 SQLite 队列/已查询记录缓存和 fsync 后的源图。上限 200 个待办、100 MiB 图片；无静默过期，空间不足明确失败。原图与 token 不写日志，token 不入队列；正式数据在电脑。操作与记录事务更新，已发送请求保持相同 operation_id 和内容；ack 验证 ID/revision/delete 后才出队。源图仅在删除或无 pending 的远程 tombstone 时清理，ack 后保留本机预览。
- 操作状态在 `operations` 表：`queued` / `retry` / `conflict` / `rejected` / `failed`。`next()` 只出 queued/retry，且同一 record 按 seq 串行。409→conflict（存顶层 `current_record`），确定 4xx→rejected，invalid_ack→failed，网络/401/403/429→retry。`retry(realm)` 把 retry/failed/rejected 改回 queued，不动 conflict。
- `prepare()` 在网络前冻结 wire `request`（去掉 image_base64）；不确定结果不得换 `operation_id`。确定 4xx 后校正删 rejected 行并 mint 新 ID。`wire()` 仅首次 upsert（`base_revision==0`）才附加 `image_base64`。
- 记录同步：revision 可由 ack 或**无 pending 的** `merge()` 推进。`hasPending` 时 query/merge 不得覆盖本地。`stale_revision` 拒绝用旧 revision 保存。`acceptServer(realm,id)` 仅用户确认后丢该记录本地 intentions、采用 conflict 快照；未确认冲突不自动覆盖。冲突 UI 只有采用电脑版本，keep-local merge 仍为 open。
- 删除：未发送且 revision=0 可本地抹掉含图；已发送或已尝试过的请求则 tombstone 排队。图片：创建必带图、之后 immutable；ack/上传后保留本机预览；仅删除或无 pending 的远程 tombstone 清源图。未同步/冲突图不得按聊天缓存策略删除。
- 识别态在记录 body `recognition_status`（pending/processing/ready/failed），与操作态无关；本机不得把待上传素材显示为已识别。客户端不能设置 `deleted`/`revision`/`recognition_status`。
- `LifeRecordsSync` 是前后台共享 HTTP 实现（生活记录是 `BackendClient` 以外的原生后台传输边界）；复用 `BackendSecurityPolicy` origin、Keystore token 和 owner，禁止重定向，连接 8s、读取 20s、单请求总截止 35s。每轮按序连续发送待办，最多 200 个或 60 秒预算；收到有效 ack 后才发下一项，断网停止本轮并保留剩余待办，后台取消后不再发新请求。先读取后端 capability；缺失/关闭时不上传图片，background_sync=false 时不在后台上传。enabled/effective 由管理面拥有，手机只消费 capabilities 与 `/life-records/observability`，不新增管理开关。
- `LifeRecordsJobService` 使用系统 JobScheduler，声明 `BIND_JOB_SERVICE`，新增 `ACCESS_NETWORK_STATE` 与 `RECEIVE_BOOT_COMPLETED` 以支持联网条件和持久任务。没有新增前台常驻服务、通知权限弹窗或精确闹钟。Job 可在普通进程退出/重启后恢复；Doze、系统调度及用户强停会延迟，不能承诺立即上传。前台每 30 秒重试，恢复前台重启计时器。
- 401/403 对相同凭证暂停自动网络请求；新凭证或手动重试重新检查。429/网络错误退避最高 15 分钟；404/501 提示后端未接入。409 保留本机修改、等待用户确认采用电脑版本，其他记录仍可同步。确定未提交的 4xx 拒绝可通过校正生成新操作；结果不确定的请求不能换 ID。
- 本机“同步与队列”显示各记录状态/待办数/最近 ack，`observe` 消费后端 `/life-records/observability`。后端未上线及 OEM 真机验收边界见 `docs/known-issues.md` 与工单 17。

## v1 credential storage

`SharedPreferences("yexuan_memery")` is the compatibility name and must not be renamed. It still holds ordinary settings: backend URL, owner ID, relay URL/topic, language, and notification settings, plus delivery seen/cursor/pending keys written only by `MobileDeliveryStateStore`. `adminToken` (access token) and `relayToken` are sensitive and are no longer retained as plaintext there. Current MethodChannels stay `presence_mobile/settings`, `presence_mobile/life_records`, and `presence_mobile/screen_observation`; do not rename them without a migration.

`AndroidKeystoreCredentialStore` encrypts values in private app preferences using a non-exportable Android Keystore key (AES-GCM on Android 6.0+, Android Keystore RSA compatibility on older supported versions). Its migration state machine is: secure value wins and removes redundant legacy plaintext; otherwise legacy is written securely and cleared only after a committed write; a failed secure write preserves the legacy value. Replacement and deletion also operate on secure storage first. Generic MethodChannel failures never include the token value. Both Flutter foreground calls and `MobileNotificationService` use this same path, so an upgraded installation keeps working without re-entering its token.

Android 原生层位于 `android/app/src/main/kotlin/com/presencekit/mobile/`。

## MainActivity.kt

The `presence_mobile/settings` channel also persists mobile appearance preferences through `getAppearancePrefs` and `setAppearancePrefs`. The legacy `nightSilent` value remains readable/writable for compatibility but no longer suppresses notifications. Fixed 23:30–06:30 quiet hours and their settings entry were removed. Proactive message frequency is not exposed until a backend consumer exists.

职责：

- 注册兼容旧安装契约的 `MethodChannel('presence_mobile/settings')`；Dart 侧通过 `PlatformSettingsChannel` 共享该通道。`yexuan_memery` 仅是历史 `SharedPreferences` 存储名，不是当前 channel 名。
- 读写兼容键 `SharedPreferences("yexuan_memery")`：后端节点、owner id、可信私网 HTTP origin、屏幕上下文上传开关、主题、备注名、后台通知开关、头像和 Flutter 语言偏好。聊天背景的 PNG 存在 `filesDir/chat_background.png`，模糊度与聊天框透明度写入 `chatBackgroundBlur` / `chatBubbleOpacity`；对应通道方法为 `pickChatBackgroundImage`、`getChatAppearance`、`saveChatAppearance`、`deleteChatAppearance`。admin/relay token 不再作为明文保存在这些键中，而由 `BackendSecurityPolicy` 委托 `AndroidKeystoreCredentialStore` 管理；语言通过 `getAppLanguage` / `setAppLanguage` 读写 `appLanguage`，只接受 `system`、`zh-CN`、`en-US`。该存储名有意不随项目改名。
- 检查通知、悬浮窗、设备管理器、无障碍权限；通知权限只在能力检查页显式请求，或用户首次开启后台通知时请求。
- 检查并引导用户授予电池优化豁免；能力页同时提供常见 OEM 自启动/后台白名单路径。
- 启动/停止 `MobileNotificationService` 和 `FloatingBubbleService`。
- 处理图片、单文件、多图片选择。
- 打开美团/淘宝，并向无障碍服务发起短窗口购物车请求。

生命周期：

- `onCreate()` 只进入沉浸式全屏，不主动弹通知权限；权限请求由能力检查页或后台通知开关触发。
- `onResume()` 在通知条已选择、登录和系统授权有效时保留可见服务，暂停原生后台订阅和补偿，改由 Flutter 处理前台消息。通知点击会以一次性
  `pendingOpenLatestMessage` 标记传给 Flutter；Flutter 在凭证恢复后消费它，完成 catch-up 并定位最新消息。
- `onStop()` 只把消费交给已经启动、仍满足通知闸门的服务，不能从后台新启动服务。
- Flutter 前台采集与 native 后台采集交接（2026-09-18）：Dart `DeviceController` Timer 在 hidden/paused/detached 停止；`onResume`/`onStop` 窗口不变。native 迟到上传仍在请求前冻结当前 origin+token（`ScreenObservationClient.credentials()`、`MobileNotificationService.postScreenContext`），不把旧会话快照发到新节点。停止 Dart Timer 不等于 native 已承担电量/步数周期上报。
- `isBackgroundNotificationServiceRunning` 直接读取 `MobileNotificationService.isServiceRunning`
  的进程内生命周期真值，不再用 SharedPreferences 历史标记判断服务是否仍在运行。

## Dart 设备门面与 MethodChannel 边界

Flutter 不在页面中直接调用平台通道：`SettingsStore`、`VoiceService`、`DeviceControlService`、`ScreenSensorService`、`RelayStatusService` 五个门面统一包装 `AppSettingsStore`，由 `ConnectionController` 和 `DeviceController` 注入使用。`AppSettingsStore` 仍保留全部 legacy 方法作为兼容实现，后续新增能力应先落到对应门面。

## BackendSecurityPolicy.kt 与 SensorAccess.kt

- `BackendSecurityPolicy` 负责 HTTPS/loopback/Tailscale/RFC1918 origin 与 relay URL 校验，拒绝公网明文和自动重定向绕过。
- `SensorAccess` 负责电量、充电状态、插入类型、步数和录音能力的 Android 读取；`readBatteryPercent` 保持旧 MethodChannel 语义，`readBatteryStatus` 返回可空的 `percent`、`charging`、`plugged`。Flutter `DeviceController` 仅在前台以 30 分钟周期上报电量/充电状态/步数，后台不另开 Dart 替代任务，不把屏幕正文写入长期记忆。

## MobileNotificationService.kt

职责：

- 在后台仅有有效订阅授权时保持 SSE；无可用订阅则直接回源，后续按 15 分钟周期安排非阻塞补偿。已连接时的 15 分钟保底闹钟不等于已安排断线回退；发现持续断开达到 1 分钟阈值后，使用同一 `PendingIntent` 提前安排补偿。重连恢复保底节奏，回前台或停用取消闹钟，迟到的旧轮次不得重新安排。阈值是回源判断，不是到达时限；重试间隔、Doze 及系统调度均可能延迟。
- 中继收到 signal-only payload 时立即请求 `/mobile/poll?limit=50&after=<lastAckedSeq>` 拉取正文；
  旧式含 `content` payload 也会忽略正文并强制回源。连续 signal 会合并为串行 poll，不直接投递空消息。
- 屏幕上下文上传开关开启时，每次周期补偿前将原生层过滤后的快照推送到 `/sensor/realtime`。
- 周期补偿调用 `/mobile/activate` 后请求 `/mobile/poll?limit=50&after=<lastAckedSeq>`，不使用
  `wait=55` 常驻长轮询；消费并持久化 `seenMobileMessageIds` 后调用 `/mobile/ack`，ack 成功后才推进共享游标。
- 中继与轮询共用 generation 裁决和同一条 `message.id` 去重、behavior、通知闸门消费管线；
  中继接管时会打断在途轮询并丢弃旧 generation 结果，避免双重弹出。
- 根据 behavior metadata 决定悬浮窗或普通通知。
- 普通通知保留 30 分钟冷却；不再按本机固定深夜时段静音。
- 普通通知标题使用 `cachedCharacterDisplayName`（Flutter 侧 `resolveCharacterDisplayName()` 的结果，
  由 `AppSettingsStore.cacheCharacterDisplayName()` 经 `MethodChannel` 写入，取不到时回退中性占位），
  不再固定显示应用名；API 28+ 用 `Notification.MessagingStyle` 让头像出现在左侧、更贴近聊天气泡观感，
  头像直接读 `MainActivity.avatarFile()`（`filesDir/profile_avatar.png`，Service 与 Activity 共享同一
  `filesDir`，无需额外传值）；低于 API 28 退回 `BigTextStyle` + `setLargeIcon()`，头像仍显示但在右侧。
- 弹窗正文只显示 `content` 按 `\n+` 切出的第一段（对齐桌面端"一段一个气泡"的切法），超过 25 字
  截断并加"…"（两行 × 15 字算下来是 30，但实测 30 会挤成三行，留了余量压到 25）；展开态也是同一份
  裁过的文本，不会露出完整多段回复。已静默收取的条数不再拼进这条弹窗，能力检查页和常驻前台状态栏
  已经展示。
- 能力检查页只读展示提醒冷却拦截的累计计数和最近原因（历史原因可能含静音）；系统配置内的通知测试模式默认关闭，开启时只绕过冷却，不改变消息消费逻辑。

### 设置与通知入口

权限申请、电池优化引导、屏幕上下文上报和开发测试操作位于「系统配置 → 权限与功能」。
消息通知统一在「设置 → 消息通知」选择；迁移后只有一个通知条开关，旧 FCM 与后台收信偏好取并集，不并行启动旧接收器。新安装的默认选择不代表已登录、已获系统权限或已成功启动。
能力检查保留只读权限、连接、中继、后台服务和诊断，兼容服务未运行不等于用户关闭了消息通知。
消息渠道被系统关闭时，权限读数与 FCM 使用同一 NotificationChannels.canShowMessages 判定。
通知偏好保存失败通过 MethodChannel 报错；Flutter 保留/回读已确认值，返回前台后重新读取系统权限。
详见 [设置与消息通知](../mobile/settings-and-notifications.md)。本次未改变 poll/ack、去重、TTL、
队列所有权或前后台交接协议，也不把悬浮权限作为普通通知前提。

注意：

- 服务每轮轮询前通过 `BackendSecurityPolicy.adminToken()` 读取访问凭证；缺失时停止服务。该策略优先使用 Android Keystore，并对旧 `SharedPreferences` token 执行安全迁移。
- 服务每轮请求前校验后端 origin；不可信 HTTP 不会建立连接，也不会发送凭证。
- 中继订阅使用独立的 `relayBaseUrl`、`relayTopic`、`relayToken`，复用 origin 信任策略，
  通过 `/<topic>/sse` 接收 ntfy 事件。
- 服务关闭自动重定向；`3xx` 不会绕过 origin 校验。
- 中继重连从 1 秒开始指数退避，最长 60 秒，成功后重置；SSE 90 秒无心跳会触发重连。
- 服务单写 `lastBackgroundPollAt`、`lastBackgroundError`、中继连接状态、最近中继心跳和最近信号时间；
  能力检查页只读展示。
- `seenMobileMessageIds`、`lastAckedSeq` 与 `pendingMobileEnvelopes` 由
  `MobileDeliveryStateStore` 单写。Activity 与 Service 同默认进程，线程锁足够。Flutter
  `setSeenMobileMessageIds` 是 merge 不是 replace；`setLastAckedMobileSeq` 单调前进。
  带 origin/owner 的迟到 persist 不得写当前 cursor 作用域。旧无身份
  `pendingMobileContents` 消费时丢弃，不插入当前聊天。
- persist→ack→cursor 顺序不变：先合并 seen，再 `/mobile/ack`，成功后才推进 `lastAckedSeq`。
  落盘失败不 ack。这不是 exactly-once 投递证明，只是单一写入口与单调游标。
- 当前 `specialUse` 前台服务不受 Android 15 `dataSync` 配额限制。`onTimeout` 仅作为防御路径保留：
  若未来 manifest 错误改回受限类型，会使中继和轮询 generation 失效、断开连接并安排恢复轮询。

## FloatingBubbleService.kt

职责：

- 用 `TYPE_APPLICATION_OVERLAY` 显示可拖动浮窗。
- 模式包括普通短句、锁屏确认、外卖/购物确认、手机自动化任务确认（`control`）。
- 锁屏模式只有用户点击确认后才调用 `DevicePolicyManager.lockNow()`。
- 购物模式会打开目标 App，并请求无障碍服务寻找“购物车”。
- `control` 模式展示任务描述，用户点“开始”后调用 `PhoneControlService.start()` 转交循环协调服务并关闭浮窗；点“取消”只关闭浮窗，不触发任何操作。

安全边界：

- 不自动支付。
- 不自动提交订单。
- 不自动确认收货。
- 不读取截图或 OCR（`control` 模式的截屏/读屏由 `YexuanAccessibilityService` 采集，见下）。
- `control` 任务必须用户在浮窗上点击“开始”才会转交 `PhoneControlService`；不会自动开始执行。

## YexuanAccessibilityService.kt

职责：

- 采集当前 `packageName`、`appLabel`、`className`、`windowTitle`、`visibleText`、`clickableText`。
- 在短窗口内查找“购物车”节点并点击节点或可点击父节点。
- 无障碍事件只记录脏标记和包名；不在事件回调中遍历节点树。
- 屏幕上下文仅在上传或能力页调试请求时按需采集，统一投递到服务 Handler 串行执行；5 秒内复用上一份完整快照。
- 手机自动化（phone_control）通用观察/执行原语，供 `PhoneControlService` 调用（companion object 公开
  静态方法，内部通过 `Handler.post` + `CountDownLatch` 从后台线程同步等待主线程结果）：
  - `capturePhoneControlObservation()`：采集当前 `packageName`/`screenTitle`/可操作节点树（最多
    120 个、深度 14，仅含可见且可点击/可编辑/可滚动/可聚焦、且有文本或辅助描述的节点）、屏幕分辨率，
    以及 API 30+ 的 `takeScreenshot()` JPEG（Base64），低版本或截屏失败时截图字段为 `null`。
  - `performTapAtRatio(xRatio, yRatio)` / `performTypeAtRatio(xRatio, yRatio, text)` /
    `performScroll(direction)`：按归一化比例坐标执行点击/输入/滚动，`dispatchGesture` 回调链路
    经过重构避免主线程自等待死锁（详见类内注释）。
  - `isSensitiveObservation(packageName, texts)`：复用被动屏幕采集已有的敏感包名/App 名/文案关键词表，
    供 `PhoneControlService` 做本地二次拦截，与后端 `sensitive_filter.py` 各自独立判断。

隐私边界：

- 当前采集的是可见文本和可点击文本摘要。
- 原生采集层先过滤密码输入框、验证码/校验码/动态码/密码关键词，银行卡/转账/支付、病历/处方/挂号/医保/诊断等页级关键词，以及支付宝、微信、云闪付、银行、医疗/健康/挂号类应用或包名。
- 被过滤页面只保留 `isBlocked` 和 `blockedReason`；不保留标题、正文、包名或 App 名。
- 独立上传开关 `screenContextUploadEnabled` 默认关闭。关闭时前台定时上传、后台轮询前上传和手动推送均禁止，原生上传采集入口也不会遍历节点树；能力页调试入口单独放行，仍可查看过滤后的本机快照。
- 2026-07 移除了按 App 的文本上传白名单（`screenTextUploadAllowedPackages` 及配套 UI/MethodChannel/Dart 门面已全部删除）。`screenContextUploadEnabled` 开启后即上传完整窗口标题/可见正文/可点击正文，唯一闸是这一个主开关；敏感 App、密码节点和页级敏感关键词三道内容拦截不受影响，仍然独立生效。

## PhoneControlService.kt

手机自动化（"computer use 手机版"）循环协调服务，协议契约见
`docs/protocols/phone-control-protocol.md`。由 `FloatingBubbleService` 的 `control` 模式浮窗在用户
点击"开始"后通过 `PhoneControlService.start(context, taskId, task)` 启动，`specialUse` 前台服务。

循环（每步）：

1. `YexuanAccessibilityService.capturePhoneControlObservation()` 采集观察（包名/标题/节点树/截图）。
2. 本地 `isSensitiveObservation()` 先过一遍——命中即以 `need_confirmation` 结束循环，不发请求。
3. `POST /phone_control/step` 上报观察 + 上一步动作/结果，取回下一步动作。
4. `status=continue`：动作再过一次本地敏感词校验（`isSensitiveAction()`，检查 `text` 字段），
   命中同样直接结束；未命中则按 `action.type`（`tap`/`type`/`scroll`）执行，
   `target_node_id` 优先从当轮观察的节点坐标换算比例，取不到才退化到 `target_point`。
5. `status=done/need_confirmation/refused`，或步数超过 20，或收到取消，循环结束。

安全边界（与后端 `sensitive_filter.py` 相互独立，任一方拦截即停，不是"后端说了算"）：

- 命中敏感页面（观察侧或动作侧）一律停到 `need_confirmation`，从不自动点击确认/支付/提交类按钮——
  这类按钮本身也会被关键词表命中。
- 一次只允许一个任务在跑；新任务到来时若已有任务在运行，直接丢弃，不排队、不打断。
- 前台常驻通知带"取消"按钮（`BroadcastReceiver` 监听 `ACTION_CANCEL`，按 `task_id` 匹配），随时可中断；
  循环结束（无论何种终态）都会发一条独立的结果通知，并停止前台服务。
- 步数上限（20）、单步间隔（600ms）均为客户端本地节流，与后端 `task_state.py` 的步数/超时上限各自独立。

## Manifest 权限

`AndroidManifest.xml` 当前声明：

- `INTERNET`
- `POST_NOTIFICATIONS`
- `FOREGROUND_SERVICE`
- `FOREGROUND_SERVICE_DATA_SYNC`
- `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`
- `SYSTEM_ALERT_WINDOW`
- Accessibility service
- Device admin receiver

`android:usesCleartextTraffic="true"` 仍用于本机/LAN HTTP 调试，但应用层会在 Flutter 和 Android 后台服务建立请求前校验 origin，并关闭自动重定向。允许 loopback、Tailscale `100.64.0.0/10`、HTTPS，以及用户明确确认过的 RFC1918 私网精确 IPv4 或 Tailscale MagicDNS `*.ts.net` HTTP origin；公网 HTTP 会直接拒绝。

23/E（2026-09-17）：评估结论为**不引入**静态 `networkSecurityConfig`——它无法表达动态可信私网 origin；继续依赖 `BackendSecurityPolicy` + 各 HTTP 入口 `followRedirects/instanceFollowRedirects=false`。运动与步数权限仅在「权限与功能」显式申请；`DeviceController.pushSensorData` 无权限时跳过 steps，不弹系统对话框。

生活记录同步补充：前台同步忙时合并后续触发，保存后立即安排下一轮；缓存读取失败不阻止上传；后台 foreground_only 的等待不阻挡恢复前台。原生共享单线程保持顺序、账号隔离、同 operation_id 重试、凭证闸门与退避。

## 按需截图（screen_observation 通道）

后端 `observe_user_screen` 通过独立 HTTP poll/result 请求活跃设备的新截图，UUID/凭据绑定、20 秒 TTL、30 秒设备新鲜度与本地授权共同门控；图像只在内存中处理。手机使用专用 `presence_mobile/screen_observation` 通道与无障碍 worker，本地授权在系统配置页（默认关闭），能力权限页仅显示状态标记；不改 mobile poll/ack/relay。真实双设备、锁屏、OEM 后台及 VLM/消息联合验收保持 open，见 known-issues。

## 环境感知与 FCM（314/315/317）

314：照度和重力监听仅随 Activity 的 onResume/onPause 生效；亮屏与分类汇总单独使用 Android 使用情况访问，默认关闭，分类仅纳入系统可见且明确分类的游戏与影音，包名不进入上报。`AmbientSensors.sample()` 遍历 `AmbientSensors.keys` 生成测量或明确的不可用事实（2026-11-16 修复空字典缺陷，回归 `AmbientSensorsTest`）；上传失败日志只记录阶段、异常类型和 HTTP 状态码。

使用概况的连续会话仅由已授权的前台用户操作发起，和消息通知条分开。通知「停止」在等待服务销毁前先撤回本次会话并通知 Flutter；定时器与锁屏/解锁事件同样检查会话归属、授权和通知可见性，不靠发出停止请求后再等下一次定时器。不会自动重启。

# 330 自动记账（已退役）

2026-12-10 工单 D 删除：自动记账 finance_ingest 已跨后端/手机/桌面核查删除；以下为历史记录。

独立 `finance.PaymentNotificationListenerService`，不复用主动通知/无障碍服务。通知读取需要系统专用授权；默认关闭，本地开关按可信后端 origin + owner 隔离。精确包名范围：微信、支付宝、工商银行、建设银行、招商银行；不扫描应用列表，不读取短信。只处理开启后的新通知；汇总通知跳过，不在重连枚举旧通知。

`presence_mobile/finance` 只承载状态、结构化候选、用户修改和同步，不承载 token 或通知全文。原文不落盘，App 私有 `finance_v1.db` 保存整数分、指纹、候选及稳定操作快照；不是额外整库加密。FinanceJobService/JobScheduler 持久任务负责有界重试，受 ROM/强停限制。关收集或撤通知权限后停止自动候选上传；手动条目可独立同步。未知/冲突保留队列，409 需选择服务端版本再编辑。卸载会清除未同步条目，换机先同步；不承诺实时或通知完整性。真机 Android14 权限、通知、后台/重启 NOT RUN。

## PK-22 消息悬浮球

主界面可见期间，消息悬浮球和聊天浮窗保持挂载但隐藏，不拦截触摸。在应用内开启时同样隐藏。主界面退到后台后，仍在运行的浮窗在原位置恢复。关闭的浮窗不会被重新启动。

API 26+ 的 MessageEdgeService 为独立、不导出的 specialUse 前台服务，使用已有 SYSTEM_ALERT_WINDOW 与通知权限，不依赖无障碍或使用记录。仅在界面可见且本机已选择后启动；迁移到通知条后，系统重建同样要求主开关、后端凭据和主通知频道都通过检查。收信回调只通知已有的窗口，不从后台另启服务。常驻通知「停止」清除选择。恢复应用重新核验权限，Android 不保证服务永不终止。

presence_mobile/settings 的 getMessageEdgeStatus 返回 supported、enabled、permission、running、huawei；running 表示实际挂载和授权状态。setMessageEdge({enabled: bool}) 返回请求是否受理，缺权限时仅打开系统授权页。messageEdgeEnabled 默认 false，messageEdgeRight 与 messageEdgeY 在本机保存吸附位置。与 FCM/兼容收信订阅分离；不变更 screenContextUploadEnabled。
