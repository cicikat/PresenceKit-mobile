# PK-22 · Android 消息边缘球与设置整理

基线：PresenceKit-mobile v2.0.3 (0fbf972)，配套核对后端 b7b0263。与 PK-21 的聊天卡片独立。

## 研究与边界

- [OpenLock](https://github.com/MalicKAbdullah/openlock/tree/3e34ff7a9e57592dbc4a73e6ea949438d1447c30) MIT。OpenLockMonitorService 用前台服务管理原生窗口，queryEvents 用在识别受保护应用，不是消息通知的必要条件。
- [taskbarandroid](https://github.com/alkisstam/taskbarandroid/tree/7b4736f97e002ff4eba360a86ce825b30eaf565c) targetSdk 37。OverlayService 管理边缘布局。LICENSES.md 仅列第三方许可，未找到项目代码的复用授权。两仓都只参考设计，不复制代码、不引入第三方依赖。
- [Android 启动限制](https://developer.android.com/about/versions/15/behavior-changes-15#fgs-sa-window)、[服务类型](https://developer.android.com/develop/background-work/services/fgs/service-types)、[华为后台支持](https://consumer.huawei.com/ca/support/content/en-us00428704/)。只允许用户在可见界面打开并可随时关闭；不申请额外无障碍、应用使用记录、设备管理，不以后台拉起规避系统。服务被系统终止时应用下次打开可恢复，不承诺鸿蒙一定常驻或 NEXT 原生兼容。
- 旧版 MessageBubble 是 Android 对话通知气泡，不是常驻窗口。普通消息由 FCM 首报与 MobileNotificationService 两路投递；FCM 预览更新不能重复提醒。FloatingBubbleService 是短时行为窗，不是日常消息入口；其启动失败不能吞掉通知。前台收信依赖中继配置，单次补收会主动退出，不能把常驻窗口绑在其生命周期上。
- 屏幕上下文并非空壳：手机可选上传 → POST /sensor/realtime（sensor.write）→ realtime_state → core/tools/screen_peek.py、core/prompt_signal_layers.py。保留默认关闭的真实授权和撤回入口，不再提供开发者试读、测试命令等面板。

## 施工与验收

1. 单独可选的原生边缘球：可见前台服务及通知停止按钮、边缘吸附和位置恢复、无正文的亮点提醒、轻微动效服从静音与系统减少动画、点击打开最新消息。不增加采集。离线或失权保留既有通知路径。拒绝、停止、重新打开、关闭收信均要如实呈现。
2. 沿用 SettingsModule、SettingsRow 和原有中英文本。清理已退役的调试入口和无效提示，真实授权、必要的告警和错误操作保留。与旧系统会话气泡区分开，避免双重气泡。
3. 用现有 Flutter 控件、原生 Kotlin/Manifest 检验开关、恢复和通知路径；检查小屏。对未接设备的情况只报告模拟证据，不擅装、推送、发版。与 PK-21 合并时重生成 l10n。

## 本地验收

- 在旧的 Android 9 模拟环境里，FCM 通知用同一个 Builder 先生成公开版本，再把它设回自身，测试方法执行完后出现 JVM 清理异常。将锁屏脱敏通知改为独立构建，断言不含原通知点击意图、不再嵌套公开版本，正常 Gradle 进程退出成功。
- Flutter 重新生成中英文；flutter analyze --no-pub 无问题。PRESENCEKIT_PROTOCOL_FIXTURES 指向同版本后端 tests/protocol_fixtures/v1，flutter test --no-pub -r expanded -j 3：651 通过，1 个外部 FastAPI 端口用例跳过。覆盖 320px 设置页、拒绝授权、恢复未运行提示、重试、关闭及开发者入口退役。
- Android :app:testDevDebugUnitTest（MessageEdgeTest、MessageBubbleTest、FcmPushTest）：6/6，Robolectric API 28。覆盖 FCM 首报、重复抑制、角标、拖动吸附、点开、前台服务停止与恢复、兼容通知和脱敏通知。
- 无在线设备。华为真机待验：拒绝后重开、锁屏/息屏及后台切换、收信提醒、系统清理后重开恢复、撤销权限及停止。未验证原生 HarmonyOS NEXT，也未改变系统后台限制。
