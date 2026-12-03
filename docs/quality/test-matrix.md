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
| Android JVM / Robolectric | CI `cd android && ./gradlew :app:testDevDebugUnitTest` | 报告及 XML 作为 CI artifact；本地本轮未运行 |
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
- GitHub Actions 结果需以本轮 feature 分支 push 后的实际运行记录为准；Branch Protection / Required Status Checks 尚未配置。

CI workflow：`.github/workflows/ci.yml`（push `main` 与 `feature/**`、PR 到 `main`）；emulator workflow：`.github/workflows/android-instrumented.yml`（同样监听 feature push）。仓库管理员仍需在 GitHub 配置 Required Status Checks；workflow 文件本身不构成保护规则。
