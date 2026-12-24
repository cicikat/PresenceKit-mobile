# 70 手机消息和设置
- [x] 修复旧消息置底、状态与移除。chat_recovery_upload_test、chat_history_reconciliation_test 和 chat_interaction_regression_test 覆盖发送中断、移除、重启、迟到回复及菜单。
- [x] 时钟进入收发详情。chat_theme_quote_test 验证点击回调。
- [x] 通知移入系统配置末尾，夜间路由和梦境选项白字。notification_settings_test 验证折叠、320px 宽度及夜间配色。
- [x] Flutter 全量测试通过 689 项，跳过 1 项。未连接真机，未安装或修改用户数据。
- [x] 对照后端 chat_log.py 和桌面历史合并逻辑，沿用现有字段，无需变更接口或权限。桌面端 ab7db16，聊天测试通过 210 项，类型检查通过。
