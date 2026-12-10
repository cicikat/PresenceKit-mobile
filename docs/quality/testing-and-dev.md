# 测试与开发

> 本篇只保留现行做法：命令、打包、测试覆盖与 CI/真机边界。带日期的历史验证记录（2026-09~10 各轮）已随 2026-12-04 文档整理移出当前树，git 历史可查；当前通过证据以 CI 与本机重跑结果为准，不引用旧记录。

## v1 签名与凭据测试

```powershell
# Dev 调试包不需要正式签名 keystore。
flutter build apk --debug --flavor dev

# 没有 android/key.properties 或其引用的 keystore 时，该命令必须失败。
flutter build apk --release --flavor prod

# Kotlin 凭据迁移策略测试（在 android/ 目录执行）。
.\gradlew.bat testDebugUnitTest
```

`CredentialMigrationTest` 覆盖 legacy 到 secure 的成功迁移与明文清理、安全写入失败时保留明文、secure 优先级、幂等性、token 替换和删除。Android Keystore 的真实操作及已安装应用恢复，仍需按 `docs/v1-release-readiness.md` 的真机流程验收。

## Kotlin 跨盘缓存规避（原工单 48）

Windows 本机项目与 Pub Cache 不同盘时，Kotlin 增量缓存会触发 `this and base files have different roots` 并回退。`android/gradle.properties` 已追加 `kotlin.incremental=false`（本项目及插件 Kotlin 编译不使用该增量缓存，保留 daemon；代价是 Kotlin 源码变化后重编耗时增加）。工具链修复或 Pub Cache 与项目同盘后，可移除该行并重新验证。


## 无线传输 / 安装 APK（AA4）

双击根目录 `AA4无线连接并传给手机.bat`。Android 11 及以上支持原生无线调试，电脑与手机需处于同一 Wi-Fi；无需先插 USB。

1. 手机打开「设置 → 开发者选项 → 无线调试」。未显示开发者选项时，通常在「关于本机」连续点击版本号，依系统提示启用；不同厂商路径可能不同。
2. 首次使用在脚本选择 `1`，手机点击「使用配对码配对设备」，保持弹窗打开，按提示输入弹窗中的 `IP:端口` 和 6 位配对码。配对码只在本机隐藏输入，不需要发给他人；脚本不保存它。
3. 返回手机「无线调试」主页，输入主页显示的 `IP:端口`。**连接端口与配对弹窗端口通常不同**。之后通常直接选择 `2` 连接，不必重复配对；若手机已忘记该电脑，则重新配对。
4. 连接后选择：`1` 安装最近修改的已有发行 APK、`2` 安装已有测试 APK、`3` 手动填写/拖入 APK 路径、`0` 仅连接。自动选择会比较对应 `dist/` 与 `build/app/outputs/flutter-apk/` 的文件修改时间，并显示完整路径、时间和大小供确认；文件修改时间不保证等同于最高版本，请核对文件。安装使用指定无线设备的 `adb -s ... install -r`，不会自动卸载、清数据或强制降级。

AA4 只连接并安装已有 APK，不会重新打包。要先打新的发行 APK 可用 AA1；也可先在 AA4 选择仅连接，再运行 AA2 / AA3 打包安装。AA2 / AA3 仍要求恰好一个 ADB 设备；USB 与 Wi-Fi 同时连接同一手机也可能被视为两台设备，拔掉 USB 后重试。测试包与发行包使用不同 package，不会互相替换。

可在仓库根通过 PowerShell 使用参数（地址取自手机当前页面）：

```powershell
# 已配对：仅连接。
.\scripts\wireless_phone.ps1 -ConnectAddress '192.168.1.10:37123' -ConnectOnly

# 指定已有 APK 无线安装，相对路径从仓库根解析。
.\scripts\wireless_phone.ps1 -ConnectAddress '192.168.1.10:37123' -ApkPath 'dist/release/PresenceKit-mobile-v1.3.0.apk'

# 可选：通过当前无线 ADB 连接，把手机 127.0.0.1:8080 转发到电脑后端。
.\scripts\wireless_phone.ps1 -ConnectAddress '192.168.1.10:37123' -ConnectOnly -ReverseBackend
```

无线传包与 app 的后端连接分别配置。默认不修改后端地址或建立隧道；需要本机后端时可显式传 `-ReverseBackend`，并保持电脑后端与 ADB 连接运行。Wi-Fi 切换、无线调试关闭或手机重启后，端口可能变化，重新运行连接并恢复隧道。连接失败时检查同一网络、AP 隔离/防火墙、手机当前连接端口；`adb pair` 不支持时更新 Android SDK Platform-Tools。使用后可关闭手机无线调试。

范围：仅本机开发工具，无跨端影响；未改 app 设置、后台服务、mobile channel 或后端/桌面能力配置。官方说明：[Android ADB 无线调试](https://developer.android.com/tools/adb#connect-to-a-device-over-wi-fi)。自动化/模拟验证不能代替真实手机首次配对、无线安装和重连验收。

## 常用命令

> 以下命令在仓库根目录执行。`flutter`/`adb` 不在 PATH 时，SDK 位置以
> `android/local.properties` 的 `flutter.sdk`、`sdk.dir` 为准（机器本地文件，不入库）。

```powershell
# Flutter 分析
$env:DART_SUPPRESS_ANALYTICS='true'
$env:APPDATA="$PWD\.tool-home"
flutter analyze

# Flutter 测试
$env:DART_SUPPRESS_ANALYTICS='true'
$env:APPDATA="$PWD\.tool-home"
flutter test

# 协议 fixture 测试默认读取同级 PresenceKit（后端）仓库；非同级布局可显式指定
$env:PRESENCEKIT_PROTOCOL_FIXTURES='D:\path\to\PresenceKit\tests\protocol_fixtures\v1'
flutter test test/protocol_fixtures_test.dart

# Debug APK（ANDROID_HOME 按本机 SDK 位置设置，或省略让 gradle 读 local.properties）
$env:DART_SUPPRESS_ANALYTICS='true'
$env:APPDATA="$PWD\.tool-home"
flutter build apk --debug --flavor dev
```

## Dev/Test 与正式包

打包入口：`AA2` 构建并安装 Dev 调试 APK；`AA1` 只构建正式发行 APK；`AA3` 在全部发行验证通过后构建正式发行 APK，并只安装到一台已授权的 Android 设备。

项目使用 Android product flavor：`dev` 与 `prod`。

- `flutter run --flavor dev`：日常开发，安装为 `com.presencekit.mobile.dev`，显示名为 `PresenceKit Dev`。
- `AA2打包测试包并给手机.bat`：构建并复制 Dev debug APK 到 `dist/dev/PresenceKit-mobile-dev.apk`，然后自动安装到唯一已授权的 Android 手机；没有设备、设备未授权或连接多个设备时明确失败，不读取正式 `android/key.properties`。
- `AA1打包发行包.bat`：只构建正式发行 APK，使用 `prod` flavor 和固定 release signing identity。
- `AA3打包发行包并传给手机.bat`：使用与 AA1 相同的正式校验流程，验证通过后安装到唯一已授权的 Android 设备。

Dev 与正式包可以同时安装；Android 会按 applicationId 隔离应用数据、SharedPreferences、Keystore、通知 channel 和组件权限。Dev 数据不能作为正式升级迁移证据。正式 `v0.2.2 → v1` 升级必须使用正式发行包，并按 `docs/v1-release-readiness.md` 的同一 signing identity 真机流程验证。

Android Studio 可在 Flutter Run Configuration 的 Flavor 字段选择 `dev` 或 `prod`；VS Code 可选择仓库提供的 `PresenceKit Dev` / `PresenceKit Prod` Flutter 启动配置。

## ADB 调试

```powershell
adb reverse tcp:8080 tcp:8080
adb install build\app\outputs\flutter-apk\app-dev-debug.apk
```

也可以用根目录：

```text
mobile_dev_control.bat
```


## 电脑浏览器预览

Flutter Web 已可编译。双击仓库根目录的 `电脑浏览器预览.bat`，脚本会探测 Flutter SDK、执行 `flutter pub get`，然后启动 Chrome 开发预览；如果 Chrome 不在 Flutter 设备列表中，则自动回退到 Edge（默认端口 `5353`）。也可以在命令行附加 Flutter 参数；脚本会把参数原样传给 `flutter run`。

浏览器预览覆盖 Flutter 页面布局和交互；通知、悬浮窗、无障碍、设备管理器、录音、文件选择等 Android 原生能力在电脑浏览器中没有真实实现。若要加载后端数据，浏览器还需要后端允许来自 `http://localhost:5353` 的 CORS 请求；否则仍可预览静态页面，但网络请求会被浏览器拦截。

颜色预设在浏览器中使用 localStorage 持久化；设置页的“导出 mod”会下载纯颜色 JSON。
浏览器不会直接写仓库。需要手动把下载的 `*.mobile-theme.json` 放入根目录 `mods/`，
再执行下一次 APK 构建。完整契约见 `docs/mobile/color-mods.md`。

## 当前测试覆盖

截至 2026-12-04，`test/` 下有 66 个 Dart 测试文件，`android/app/src/test/` 下有 11 个 Kotlin 单元测试文件。完整清单以目录为准（`ls test/`），下面只列关键文件与覆盖说明；文件数量是源码盘点，不代表本轮已执行通过。

关键 Dart 文件：

- `flutter_structure_gate_test.dart`（结构门禁：行数上限、part 禁令、models 叶子层、widgets 不直连 backend_client、协作者不反向 import 组合根）
- `app_shell_structure_test.dart`（app_shell ≤650 行与会话启动顺序）
- `device_lifecycle_matrix_contract_test.dart`（读取 `docs/android/device-lifecycle-matrix.json` 守格式）
- 其余按域分布于聊天恢复/历史/投递、连接、能力、生活记录、财务、本地化等主题，见下方分节说明。

Kotlin 单元测试（11 个）：`CredentialMigrationTest`、`BackendSecurityPolicyTest`、`LifeRecordsTest`、`FinanceTest`、`MobileDeliveryStateStoreTest`、`SettingsChannelDeliveryTest`、`MobileNotificationDeliveryTest`、`MobilePullRecoveryTest`、`MobileNetworkObserverTest`、`AmbientSensorsTest`、`FcmPushTest`。

### UI / 模型基础

- `widget_test.dart`：
  - `PromptAssets.fromJson`、`DreamSettings.fromJson` 的纯函数单测。
  - `MyApp` smoke test：启动后主界面出现文案 "TA"、输入框文案"对他说些什么…"。
  - `SystemSettingsSheet`：访问 Token 入口排在能力检查之前，点击"更换"触发回调。
  - `DreamPage`：保留独立作曲框和"醒来"退出按钮。
- `theme_controller_test.dart`：多预设保存/恢复、旧单色盘迁移、重置/删除和颜色 mod 往返解析。
- `profile_appearance_controller_test.dart`：外观恢复、角色资料隔离、头像取消/失败不覆盖、日夜背景分槽保存与重置。
- `capability_settings_controller_test.dart`：后台通知/表情/语音开关持久化，能力快照读取现有 Chat/Garden/Device 状态。
- `attachment_coordinator_test.dart`：取消选取、类型/大小拒绝、图片预览名截断。
- `locale_controller_test.dart`：默认跟随系统、持久化恢复、未知值回退，以及 `中文 → English → 中文` 即时切换和存储往返。
- `localization_contract_test.dart`：中英文 ARB 消息 key 完全一致、所有翻译非空，以及 `l10n.yaml` 保持生成输出与未翻译报告配置。


### 后端请求层

- `backend_client_error_test.dart`：`BackendClient.debugExtractError` 纯函数在 401/403/429/其他状态码、有/无 JSON body 时的文案分支。
- `backend_client_request_test.dart`（新增）：用实现 `dart:io` `HttpClient`/`HttpClientRequest`/`HttpClientResponse` 接口的假对象（不依赖真实 socket）驱动 `BackendClient._request` 端到端路径——
  - base url 拼接（GET/POST 请求命中 `baseUrl + path`，带 `Authorization: Bearer` 头）；
  - 空 token / 不受信 base url 在发请求前就被拒绝；
  - 200 且 body 是 JSON object 时正常解析，body 不是 object 时报错；
  - 非 200 响应按状态码走 `_extractError`（403 带 detail、401 固定文案）；
  - socket 异常 / 超时 / 响应体不是合法 JSON 三条异常路径分别映射到对应的中文提示。
  - `BackendClient` 为此增加了 `httpClientFactory` 构造参数（默认仍是 `HttpClient.new`），只做了测试驱动的最小可注入性改动，不改变生产行为。

### mobile poll 生命周期

- `foreground_mobile_delivery_contract_test.dart`：
  - `BackendChatResponse.fromJson` 的 `msg_id`/`turn_id` 解析与回退。
  - 前台投递：收到消息先持久化 `seenMobileMessageIds` 再按批次最大 seq ack，并推进游标。
  - ack 网络调用失败时消息仍展示、游标不推进、重试时 `after` 仍为旧值。
  - 同步回复（`sendChat` 返回）与随后 poll 回来的同一条消息按 id 对账去重，不按内容指纹误判。
- `mobile_poll_lifecycle_test.dart`（新增，补前一份文件未覆盖的两块）：
  - ack **网络调用成功但游标持久化失败**（`saveLastAckedMobileSeq` 抛错）时，内存态和下一轮 poll 的 `after` 参数都不能推进——区别于"ack 网络调用本身失败"的既有用例。
  - 同一条消息（同 id/同 seq）在后续 poll 批次里被再次投递时，按 id 去重，不会重复展示。
- `background_status_test.dart`：`RelayConnectionStatus.connected` 的新鲜度窗口（3 分钟心跳）判定。
- `android_relay_signal_contract_test.dart`：直接读取 `MobileNotificationService.kt` 源码文本，断言中继信号事件（`signal` 字段）会转入认证 poll、旧版 `content` 字段负载不会被直接投递。这是"源码文本契约"，不是运行时行为测试。现亦断言 `MobileDeliveryChannel` 承接 consume/merge，服务不再标注 Intentional dual write。
- `mobile_catchup_state_test.dart`：seen 落盘失败不 ack；persist 途中换 origin/owner 不得推进当前 cursor。
- Android Robolectric：`MobileDeliveryStateStoreTest`（merge、单调 ack、身份 envelope、legacy 丢弃、作用域、并发）与 `SettingsChannelDeliveryTest`（真实 `MobileDeliveryChannel` 分发 + store 读写）。真机通知点击仍 observe。

### Android MethodChannel

- `method_channel_contract_test.dart`（新增）：用 `TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler` mock 平台侧，覆盖 `presence_mobile/settings` 通道里"最缺"的三类方法——
  - 后台服务启停：`start/stopBackgroundNotifications`、`isBackgroundNotificationServiceRunning`、`getBackgroundPollStatus`、`getRelayConnectionStatus`、`getNotificationGateStatus`、`debugBackgroundDelivery`；
  - 无障碍：`isAccessibilityServiceEnabled`、`requestAccessibilityPermission`、`captureScreenContext`（ForUpload）；
  - 悬浮窗：`canDrawOverlays`、`showFloatingBubble`/`showOrderBubble`、`hideFloatingBubble`、`isDeviceAdminActive`、`requestDeviceAdmin`、`lockScreen`、`openShoppingApp`。
  - 每个方法验证：调用的方法名、参数形状（如 `{'target': ...}`）、返回值如何被 `AppSettingsStore` 解析成 Dart 模型、以及平台侧抛 `PlatformException` 时的兜底值。
  - 语言偏好：`getAppLanguage` / `setAppLanguage` 的通道方法名和 `value` 参数。
  - `PlatformSettingsChannel` 为此保留了 `debugForceChannelAvailable` 测试钩子：`flutter test` 始终以宿主 OS（如 Windows）运行，`Platform.isAndroid` 恒为 `false`，不加这个测试钩子的话所有方法在测试里都会被早退守卫直接短路，永远走不到 channel 调用。生产环境该值恒为 `false`，不影响真机行为。
- `no_hardcoded_qq_number_test.dart`：扫描 `lib/`、`android/`、`docs/`、`test/` 下的文本文件，确保真实 QQ 号不会被提交进仓库（与 `PresenceKit` 后端仓库的同名测试各自独立，是镜像关系，不是重复）。
- `app_shell_structure_test.dart`：守住 `app_shell.dart` 上限 `<= 650`（当前约 630 行），并断言历史 `part` 结构不再回到入口。

### 仍未覆盖（真实缺口，不是文档没写）

- `presence_mobile/settings` 通道里除上述三类之外的方法（`Backend`/`RelayBaseUrl`/`RelayToken`/`RelayTopic`/`OwnerUserId`、自定义主题、头像与文件选取、可信明文域名等）暂无契约测试。
- `BackendClient.uploadFiles`（multipart 上传）、`fetchDiagnostics`（并发聚合多个只读端点）、`updatePromptAssets`/`updateDreamSettings`（PATCH 分支）没有针对请求层的专门测试，只在别处被间接调用。
- Android 原生代码中通知闸门、无障碍采集、悬浮窗确认、设备管理器锁屏仍无运行时测试；delivery store/channel 已有 Robolectric 单测。`android_relay_signal_contract_test.dart` 对中继路径仍是源码文本契约。真机 instrumented 覆盖见 `docs/android/instrumented-testing.md`。
- 后台原生 poll 与前台 `_pollMobile` 的交接时机（`isBackgroundNotificationServiceRunning() == true` 时前台跳过 poll）目前只在 Dart 侧假设为真，没有场景化测试验证切换瞬间的行为。

## CI、发布与真机边界

`.github/workflows/ci.yml` 在 main push / PR 执行 `flutter pub get`、`flutter gen-l10n`、`flutter analyze` 和全量 `flutter test`。（2026-12-10 工单 D 已删除自动记账；`finance-native` job 与 `financeContract` 回归随之退役）独立的 `.github/workflows/android-instrumented.yml` 会在 API 35 模拟器执行 `connectedDevDebugAndroidTest`，覆盖部分 Android 框架级契约；它不覆盖 OEM 权限页面、真实通知投递、Doze、进程被杀、设备重启或网络恢复等真机生命周期场景。

`.github/workflows/release.yml` 当前使用 `prod` flavor，并在构建前接受 Android SDK license、安装项目要求的 `ndk;30.0.14904198`；它要求四个 GitHub Actions signing secrets（`ANDROID_KEYSTORE_BASE64`、`ANDROID_KEYSTORE_PASSWORD`、`ANDROID_KEY_ALIAS`、`ANDROID_KEY_PASSWORD`），构建后校验 `com.presencekit.mobile`，并将 APK 上传为 Actions artifact。它仍不会自动把 APK 挂到 GitHub Release，正式 Release 的 APK 附件仍需按发行指南手动上传。该 workflow 支持 tag push 和 `workflow_dispatch`，可用已存在的 v1 tag 重跑。

仍需补充或保留为发布前人工验收的范围：

- Android instrumented test：通知闸门、无障碍过滤、悬浮窗确认、设备管理器锁屏、Keystore 迁移与安装后恢复；
- 后台 relay 在 Doze、进程被杀、设备重启、网络断开/恢复时的真机矩阵；
- 前台 poll 与后台服务交接瞬间的场景化测试；
- 正式签名包的安装、同包升级、替换/删除凭据和失败回滚；
- `/mobile/chat`、poll/ack 与后端、桌面端固定 commit 的跨仓协议兼容测试。
