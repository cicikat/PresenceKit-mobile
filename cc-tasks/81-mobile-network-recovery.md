# 81 手机切网与连接恢复

- [x] 复现并隔离并发超时、切网前后新旧连接池相互干扰。用回环 HTTP 和延迟失败检查并发请求、后续请求。`backend_transport_recovery_test.dart` 的 network81 两项在旧版均失败，修复后与 `backend_client_request_test.dart` 合计 39 项通过。
- [x] 切网及收信失败后用即时 poll 确认恢复。模拟网络事件、失败和空收件箱，检查恢复后回到 25 秒长轮询。`chat_recovery_upload_test.dart` 的 network81 两项均先失败后通过。
- [x] 核对收发、会话与后台边界，更新现行文档，执行 Flutter 回归和分析。9 个套件 161 项通过，含 `network81 pool reset leaves a pending write intact`、队列、上传、交互、实时与 poll 生命周期。7 个 Dart 文件 analyze 无问题。后台、管理面板和桌面收件契约未变，无跨端影响。
- [ ] 核验正式包签名与递增版本号，按用户要求保留数据升级并复查。
- [ ] 真机 Dev 包在直连、VPN、Wi-Fi 和蜂窝之间切换，核对前后台恢复、消息不丢不重复，记录失败阶段。

仅改手机端，不改变系统代理、信任策略、服务端契约或自动重发策略。
