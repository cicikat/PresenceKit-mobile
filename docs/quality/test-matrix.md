# Mobile Test Matrix

功能到页面、操作和状态的完整映射见[产品功能地图](../product-feature-map.md)。下表区分变更文件门禁、全仓历史诊断基线与真实设备验收；任何未执行项目都不标成通过。

| 能力/风险 | 自动化命令或 CI 门禁 | 尚需真实设备验收 |
|---|---|---|
| 架构边界、文件上限、models/widgets/controllers 依赖 | `flutter test test/flutter_structure_gate_test.dart`；全量 `flutter test` 也运行该门禁 | PR CI 同命令；真实页面导航与原生插件边界 |
| Dart 严格分析 | `flutter analyze <changed Dart files>`；`python3 scripts/check-dart-analysis-baseline.py` 对全仓同规则结果做诊断数回归检查 | 修复全仓历史诊断后再要求全仓零诊断；当前 245 条记录在 `scripts/dart-analysis-baseline.json` |
| Dart 格式 | `dart format --output=none --set-exit-if-changed <changed Dart files>` | 全仓尚有 48 个未改动 Dart 文件存在格式差异，不在本轮批量重格式化 |
| Dart 单元、Widget、协议回归 | `flutter test` | 手工验收布局、系统弹窗与无障碍 |
| 功能地图引用 | `python3 scripts/check-product-feature-map.py` | PR CI 检查路径存在性 |
| MethodChannel 协议 | `flutter test test/method_channel_contract_test.dart` | 真机权限、系统回调及 Android/iOS 差异 |
| Android JVM / Robolectric | CI `cd android && ./gradlew :app:testDevDebugUnitTest`；另有仅作诊断的 `FcmPushTest` 类级隔离 workflow | 修复后的完整 JVM suite 等待 CI；本地未运行（sandbox 未配置 Android SDK）；API 28 通知版本递归已定位，见下方 run 记录 |
| Android emulator instrumentation | CI `cd android && ./gradlew connectedDevDebugAndroidTest` | API 35 emulator 不替代实际手机/OEM 测试；本地本轮未运行 |
| Dev APK | CI `flutter build apk --flavor dev --debug` | 真机安装、升级及启动；本地本轮未运行 |
| 无线/推送/后台生命周期 | Flutter tests + JVM tests | 真机弱网、锁屏、杀进程、OEM 电池策略；暂未自动化 |
| 主题导入导出与设置持久化 | controller/json/widget tests | Android/iOS 文件选择器与重启后的设置恢复；完整 UI 端到端仍有缺口 |

## 本轮本地执行记录（2026-12-03 sandbox）

- Flutter 3.32.0 / Dart 3.8.0：`flutter pub get` 与 `flutter gen-l10n` 均通过。
- 本轮 13 个变更 Dart 文件：`flutter analyze --no-pub <13 files>` 通过，0 issues；`dart format --output=none --set-exit-if-changed <13 files>` 通过，0 个文件需要格式化。
- 全仓 `flutter analyze --no-pub` **未通过**：245 条现存诊断（3 errors、51 warnings、191 infos）。门禁规则没有关闭；全仓回归脚本逐 severity/rule 比较该基线，当前 `python3 scripts/check-dart-analysis-baseline.py` 通过，未增加诊断。该结果不是“全仓静态分析零问题”。
- `flutter test`：529 项全部通过。产品功能地图检查通过，42 个 Dart 路径引用均存在。
- `flutter doctor -v` 显示 Android SDK 未安装；因此本地 Gradle/JVM、ktlint、emulator instrumented tests 与 Dev APK 均未执行。Flutter SDK 位于临时目录，不随仓库提交。

## 本轮 GitHub Actions 与 JVM 诊断（2026-12-03）

- CI run [47090584455](https://github.com/cicikat/PresenceKit-mobile/actions/runs/47090584455)，提交 `141b04bfbcb9891e36eb2f5df49e499826743bfc`：`flutter` 与 `finance-native` 成功；`kotlin-quality` 未通过。
- 第一次 JVM job 在依赖解析阶段遇到 Maven Central HTTP 429（Kotlin 2.0.21 相关 artifacts），当次没有启动测试。重跑后依赖解析和 Kotlin lint/format 检查均通过，但完整 `:app:testDevDebugUnitTest` 运行 1 小时后仍被 job 限时取消。
- 重跑逐测试事件记录到 10 个测试方法通过；`FcmPushTest.onlyCurrentOptedInBackgroundInstallationPostsOneNotification` 本身通过。之后最后一条事件为 `FcmPushTest > classMethod STARTED`，没有对应完成事件，也没有后续测试事件。该现象指向 FCM 测试完成后的类级/runner 生命周期阶段卡住；已检查 FcmPushTest 与 `FcmPush` 通知实现，但尚未隔离具体阻塞代码，因此不能声称 JVM 套件通过。
- JVM artifact 已上传，但仅含 0 字节 `test-results/testDevDebugUnitTest/binary/output.bin`，没有 JUnit XML。测试未删除、未跳过，断言和范围未缩小；完整 suite 的执行命令和测试范围保持不变。
- 前一轮 feature CI run [47102707469](https://github.com/cicikat/PresenceKit-mobile/actions/runs/47102707469)，提交 `204355319894487e728757b4f7e59002faa8ff65`：`flutter`、`finance-native` 成功；`kotlin-quality` 在 1 小时 18 秒后仍因同一 `classMethod` 生命周期事件取消。对应 emulator run [47102707656](https://github.com/cicikat/PresenceKit-mobile/actions/runs/47102707656) 成功。
- `.github/workflows/android-jvm-isolation.yml` 在提交 `24776cc0a08d4e4f07c69f4d012b99d5fb73ecfd` 上运行：[隔离 run 47113832170](https://github.com/cicikat/PresenceKit-mobile/actions/runs/47113832170) 以诊断 watchdog 的预期退出码失败（不是断言失败）；它额外仅按类运行完整 `FcmPushTest`，不会替代或缩小全量 suite。artifact 名为 `fcm-jvm-diagnostic-24776cc0a08d4e4f07c69f4d012b99d5fb73ecfd`，含完整 Gradle 日志、两份线程快照、Java 进程列表与进程树。
- 隔离日志再次记录 `onlyCurrentOptedInBackgroundInstallationPostsOneNotification PASSED`，随后停在 `FcmPushTest > classMethod STARTED`。Test worker 随后报 `NoClassDefFoundError: Could not initialize class java.lang.StackTraceElement$HashedModules`；异常处理期间再次抛出同一错误，未留下其初始化失败的底层原因。两个相隔 17 秒的快照显示 Gradle Test Executor 1（PID 4114）仍存活，但没有 `main`/`Test worker` 线程，Robolectric `queued-work-looper` 在 `ShadowPausedMessageQueue.nativePollOnce` 等待，另有池线程在队列等待。证据将卡点缩小到异常后的 Robolectric/JVM worker 收尾与退出阶段，但尚不能安全归因到具体业务代码或直接修复；没有删除、跳过测试或弱化断言。
- 同 SHA 的 emulator run [47113832031](https://github.com/cicikat/PresenceKit-mobile/actions/runs/47113832031) 成功。完整 CI run [47113831983](https://github.com/cicikat/PresenceKit-mobile/actions/runs/47113831983) 当时 `flutter`、`finance-native` 成功，`kotlin-quality` 仍在运行；该 required check 未通过前不得合并。YAML 解析、内嵌 Bash `bash -n` 和 `git diff --check` 通过；环境未安装 `actionlint`、`shellcheck`。
- JFR 隔离 run [47121511503](https://github.com/cicikat/PresenceKit-mobile/actions/runs/47121511503) 的 profile 执行采样在 API 28 `SDK 28 Main Thread` 捕获连续重复的 `Notification.cloneInto` 与 Robolectric instrumented `cloneInto` 帧；HotSpot 异常日志于 14:03:13.336 UTC 记录 `StackOverflowError` 抛自 `android.util.ArrayMap.allocArrays`。这与 [AOSP Android 9 Notification.java](https://github.com/aosp-mirror/platform_frameworks_base/blob/android-9.0.0_r1/core/java/android/app/Notification.java#L2313) 的递归 `publicVersion` 克隆实现吻合：API 28 `Builder.build()` 返回内部 `mN`，`setPublicVersion()` 先挂接子通知再克隆参数；原 `FcmPush.post()` 复用同一个 Builder，使参数与目标别名并形成递归 `publicVersion` 链。`StackTraceElement$HashedModules` 是随后 Robolectric 栈清理阶段的次生异常。
- 已修复为 public/private 通知分别创建 Builder，并在 `FcmPushTest` 增加 private visibility 与 publicVersion 非递归断言；未删测、跳测或减弱断言。修复后的完整 JVM CI 等待本次 push 验证。修复前 CI [47121511447](https://github.com/cicikat/PresenceKit-mobile/actions/runs/47121511447) 当时 `flutter`、`finance-native` 成功而 `kotlin-quality` 仍运行；emulator run [47121511508](https://github.com/cicikat/PresenceKit-mobile/actions/runs/47121511508) 成功。

## CI 门禁与 Branch Protection

CI workflow：`.github/workflows/ci.yml`（push `main` 与 `feature/**`、PR 到 `main`）；emulator workflow：`.github/workflows/android-instrumented.yml`（同样监听 feature push）；定向诊断见 `.github/workflows/android-jvm-isolation.yml`。JVM job 当前限时 60 分钟并上传测试结果 artifact；该时限仍不足以完成本轮完整 suite。

已在 `main` 配置并通过 GitHub API 回读验证 Required Status Checks：`flutter`、`kotlin-quality`、`finance-native`、`emulator-contract`。要求分支最新（strict），管理员强制执行；没有额外设置 PR review 数量或推送限制。由于 `kotlin-quality` 尚未成功，合并会被该 required check 阻止。代码仅推送至 `feature/frontend-hardening`，未推送 `main`、未合并或强推。
