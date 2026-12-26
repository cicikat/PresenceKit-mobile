# 已知问题与技术债（活文档）


> 本文件只保留可证未解决的条目（open / observe / roadmap）。已修复、已关闭与历史验收流水已随 2026-12-04 文档整理移出当前树，git 历史可查；新条目按「影响、证据、建议方向」记入，修复后删除本条（后端同口径）。
> 大量条目同属一类：代码与自动化已完成，只差真机/真实后端验收（observe）——这类不算代码缺陷，但未验收前不销账。

## open（功能/接口缺口）

- **手机缺 scoped 只读请求状态端点**：`final_only` 尚无 scoped 只读 running 查询；HTTP/WS 连通不能证明执行中，重启 unknown 不自动重发。后端已有 desktop request endpoint，不能直接给手机复用。建议只读 `GET /mobile/chat/requests/{request_id}`（Bearer + `X-Presence-Session` 固定 owner/char/domain/session，只返回状态枚举与已有 turn_id，不触发生成/重试）。本机未完成条目仍受既有 100 条/64MiB 容量限制。详见 [reliable-message-delivery.md](mobile/reliable-message-delivery.md)。
- **感知观测未统一**：尚无逐项「硬件支持 → OS 授权 → 本机意愿 → 后端 effective → 最近成功上报/错误」的统一观测；运动授权不等于计步硬件支持，本机读数不等于上报成功。需要后端只读观测及手机消费闭环。入口现状见 [native-capabilities.md](android/native-capabilities.md)。
- **生产 `/ws/mobile` 路由未证实**：公网与 loopback 匿名 Upgrade 均 404，需核查部署/路由/鉴权拒绝行为；当前前台收件靠 HTTP poll，独立 WS 与 token 流式、独立多设备游标、共享连接池仍为 roadmap。
- **网络请求总期限缺口（前台收件）**：真实本地 HTTPS CONNECT 黑洞代理可使 BackendClient 超过期限仍在途（实验显式配置代理，不等于已复现用户 V2Ray 路径）；前台单任务收件持续复用该请求。收件侧已有 HttpRequestBudget 与取消（见 reliable-message-delivery），发送/上传侧的阶段总期限与网络变化恢复仍不完整。先补 deadline/取消与连续收件，再谈独立 WS。
- **后台无信号时的补偿间隔**：后台无信号依旧依赖 15 分钟系统补偿；consume 到呈现之间存在崩溃窗口（native consume 后呈现前崩溃无事务确认）；后台 artifacts/sticker 字段仍不完整。
- **legacy 工具回执缺关联**：旧 failed 回执无阶段证据时保守标 unknown；legacy 工具缺关联键无法追溯。后端进程内 request receipt 到期/重启不承诺 exactly-once；建议另做持久 receipt + claim/ack handoff，不自动重新执行未知工具结果。
- **梦境与跑团（observe）**：入梦页支持自然、剧本和按节点能力开放的跑团，心镜仅预留。世界层、记忆范围、感知边界和清明模式已移到入梦页。场景卡、剧本节奏、收集摘要及跑团双通道仍待真实后端与手机联合验收。跑团历史记录只有请求关联号，重进后无法从它推算回合号，仅允许修正有明确目标的回合。后端更早记录的游标按随机条目 ID 比较，跨页可能遗漏，手机端去重并按时间排列，仍需后端验证。
- **设置与权限**：手机只读展示模型路由。模型切换、梦境世界书和破限由管理端配置。密码保险箱接口仍要求 `admin`，普通 `mobile` 令牌不能访问，后续单独评估最小权限方案。
- **Dream 预设恢复偶发失败**：`dream_appearance_test` 曾出现 1 次 `Unknown dream preset`（`DreamAppearanceController.select`），单独重跑与随后全量均通过，根因未定位。save 使用 `DateTime.now().microsecondsSinceEpoch` 构造 ID，疑似快速连续保存时 ID 碰撞，未独立证实；建议另单注入时钟/ID 生成器复现并保证唯一性，不以重试隐藏失败。
- **正式构建脚本版本比较**：`build_release.ps1` 在传入 versionCode 等于 pubspec 时拒绝构建（"must be greater than"）。建议独立修复版本比较：允许构建 pubspec 所声明的新版本，同时保留安装版本递增与已有产物禁止覆盖。本条未修前，正式构建需绕行同签名独立核验。
- **生活记录原图回读与本机入口缺口**：生活记录仍无独立原图读取端点，被 LRU 清理或旧版删除的图片无法由服务端回读（聊天历史原图走 `GET /chat/media/{sha256}`，不恢复生活记录已删文件）；Dart 侧尚无「清除 rejected」按钮、缓存上限设置入口和队列页跳转。keep-local 冲突合并入口同样未做（冲突只提供采用电脑版本）。
- **生活记录识别失败任务**：只读查询后端生活记录 SQLite jobs 曾发现 2 个 ValidationError、1 个 JSONDecodeError（均 failed，已上传后识别结果处理失败）；未重试识别，管理面 `/life-records/observability` 可继续查看。
- **API 思考展开（roadmap）**：后端默认存档 API 已返回思考并提供 admin-only 列表/详情；手机 UI、受限读取契约及聊天 turn_id 关联尚未实现，不能把管理员凭据发给手机作为替代。
- **主动消息频率偏好未接入**：`proactiveRate` 偏好后端没有对应调度字段、本机也没有消费者；设置已从 UI 移除，保留字段仅兼容旧数据，重新接入前不得标记为已生效。
- **Inline 字效历史不可恢复（roadmap）**：后端 chat-log 历史是纯文本，重载无法恢复已丢弃的 display 样式；独立 Dream/group transport 未扩展该字效。

## observe（实现完成，待真机/真实环境验收）

- **通知栏真机边界**：Android 14+ 可手动划掉常驻条，开关反映授权及服务运行状态，不检测是否被划掉。熄屏送达、OEM 省电限制、跨网络恢复、真实中继与通知点击回聊天未真机复验。没有中继时仅定期检查，不保证即时到达。

- **T4 Session Scope 真机验收**：Session 失效停止重绑重发与转写 grant 接入已完成本地合同/回归检查；真实手机对话、录音、角色/连接变化、前后台、Session 过期、后端重启、断网恢复、不重绑不重放、迟到响应隔离、owner 共享 poll/ACK 的真机证据均 NOT RUN，未发布 APK。后端强制 Session 后必须配套已迁移客户端，最终三仓 matrix 仍未验证。
- **330 自动记账真机链路**：本地原生/真实 HTTP 后端持久化与 Flutter 确认页已完成，同签名覆盖安装已验；财务通知读取尚未授权，Android 14 真实支付通知、ROM 限制、授权往返、后台/杀进程/重启、已安装 Flutter 全链路和真实角色查询仍 NOT RUN。见 [auto-bookkeeping.md](mobile/auto-bookkeeping.md)。
- **设备生命周期矩阵 18 项全 not-run**：基线见 [device-lifecycle-matrix.md](android/device-lifecycle-matrix.md) 与同目录 JSON（`test/device_lifecycle_matrix_contract_test.dart` 守格式）；含身份切换、本机角色切换、采集交接、无隐式索权等项。
- **工单 308 真机投递验收**：待连接设备运行五连发、断网及 Wi-Fi/移动网络/VPN 切换、后台唤醒、杀进程和附件混发；需记录原 request_id 对账、状态转换、通知 inbox 与发件队列独立性。测试用例使用合成连接和数据。
- **冷启动旧 unknown 闪现（工单 59）**：已用历史 gate 阻塞复现并修复本机 unknown 恢复投影，build83 两轮冷启动连续 10/8 帧未再捕获旧气泡；完整 OEM/弱网矩阵仍 observe。
- **旧 user-only 历史兼容边界（工单 58）**：手机只在历史投影隐藏无关联键、无回复且含 writer 尾注的旧 user-only 块；8 条线上样本的逐页验收与 OEM 生命周期仍未完成。
- **设备重启后的通知栏**：尚未实现通知栏开机恢复，重启或强行停止后需重新打开应用。
- **本机 Flutter tester 回环故障（环境）**：本机多次运行 `flutter test` 时 tester 在断言前报 `HttpException: Connection closed before full header was received`（目标为随机 127.0.0.1 端口）；`flutter analyze` 与 Debug APK 构建可正常完成。新增 widget test 可静态编译，但无法在本机实际执行断言。建议排查本机回环连接、防火墙、安全软件与 Flutter SDK tester 进程；修复后重跑完整测试。此条为开发机环境问题，不是产品缺陷。
- **Dream/STT/屏幕观察等真机矩阵**：Dream 真机 GPU/软键盘/相册/OEM/重启与功耗未验收（Shader 降级保留静态配色）；录音转写语调凭据请求层验证通过，实际麦克风与 STT 联调未验收（新 STT 默认关闭，配置在后端管理面）；按需截图的真实双设备、锁屏、OEM 后台及 VLM/消息联合验收未完成。

## 结构债（current）

- **超限冻结文件**：`lib/widgets/settings_editor_widgets.dart`（1013）、`theme_widgets.dart`（837）、`settings_widgets.dart`（815）超过 650 通用上限，结构门禁冻结在实测值，只许 shrink。拆分计划见 [flutter-structure.md](mobile/flutter-structure.md)。
- **app_shell 组合根**：已收敛至 630 行（门禁 ≤650），只保留 DI、路由、生命周期、可信 origin 确认和跨域连接；不得再加领域状态。

> 修复前请先对照代码确认问题仍存在；修复后删除本条。
