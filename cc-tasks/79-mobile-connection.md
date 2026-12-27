# 79 手机聊天误报断线
- [x] 收件与同步故障分开，首次临时失败退避，连续失败提示。mobile_receive_loop_test.dart 的 one live timeout、failed ACK、inbox persistence 用例通过。
- [x] 刷新替换旧轮询，立即补收。refresh replaces live poll 用例验证迟到错误不影响新连接。
- [x] mobile_receive_loop、mobile_catchup_state、chat_recovery_upload、mobile_outbox_deadline、chat_interaction_regression、ui_regression_51 六组共 122 项通过。变更文件静态分析无问题。
- 无跨端影响。仅调整 Flutter 前台状态和刷新，保留原有先保存再回执、去重及会话隔离，不改接口、存储格式、后台服务或权限。
- 真机复现未运行，未发布安装包。