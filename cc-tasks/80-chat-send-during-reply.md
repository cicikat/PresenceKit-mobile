# 80 手机在上一条回复生成时继续发送

- [x] 已复现。`chat_recovery_upload_test.dart` 用例 80 在旧实现收到同请求 running 后仍只发出 1 次，预期 2 次。用例 55 覆盖无回执时 60 秒过期。
- [x] `conversation_control.dart` 按会话状态与请求号放行，`chat_dispatch.dart` 继续独立对账。用例 80 已通过，等待 65 秒后两条仍在发送，第一条返回不会清掉第二条。
- [x] `chat_recovery_upload_test.dart`、`mobile_outbox_deadline_test.dart`、`chat_interaction_regression_test.dart`、`chat_tasks_test.dart` 共 107 项通过。含两项 80 回归，覆盖无关回执不放行、重复回执、连发、乱序回复、后台查询、断线、超时重试、取消和重启。改动 Dart 文件静态检查通过。已更新 `docs/mobile/reliable-message-delivery.md`。沿用原有控制面，不改服务端、桌面端或存储协议。
- [ ] 真机验证待连接设备。未安装或发布 APK。
