# 04 手机设置与通知闭环

范围：设置盘点、通知入口合并、真实状态与保存失败处理。后端全局/角色设置工单 02 由其他施工者负责；本单沿用既有接口，不复制后端权限规则。

- [x] 读取当前规则、源码、通知链与开发环境；基线 `538246f`，原有工单删除项保持不动。
- [x] 完成设置作用域/消费者盘点及通知最短使用说明：`docs/mobile/settings-and-notifications.md`，移除无显示消费者的 infoStrip 控件，旧字段保留兼容。
- [x] 保存失败先复现：`capability_settings_controller_test.dart` 出现 Expected false / Actual true，修复后通过；新增 `notification_settings_test.dart` 覆盖权限拒绝、FCM/兼容状态、失败和回读。
- [x] 合并日常通知入口：`NotificationSettings`，中继/FCM 放高级接收方式；配置选择与权限/后台状态分开。
- [x] 保存 persist-first、busy 防连点、恢复回读；Native 权限判断增加消息渠道禁用检测，共用 `NotificationChannels.canShowMessages`。
- [x] 定向 Flutter 验证：8 文件 26 项通过；Android Dev 定向 9 项通过（NotificationConsentTest 2、MobileNotificationDeliveryTest 2、SettingsChannelDeliveryTest 5）；静态分析无问题。差异与换行检查后按规则交付 main。
- [ ] 真机：ADB 当前无设备；不得以自动测试冒充设备验收。

三面检查：此项是手机本地通知偏好与原生通道，不新增后端配置、桌面开关或 wire 字段；须核对现有后端队列/信号与手机消费、ack、去重和点击定位。不得改真实凭据或生产数据。

运行方式：隔离副本中 `flutter test --no-pub` 指定能力设置、通知、ambient、screen、poll、本地化、结构与 shell 文件；`flutter analyze --no-pub`；Gradle `:app:testDevDebugUnitTest` 指定上述三个类。前后台与 ACK 原链未改；真实点击定位/FCM 到达待设备验收。无正式 APK、生产安装或外部服务配置修改。
