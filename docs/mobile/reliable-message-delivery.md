# 手机可靠消息收件（现行实现）

本篇是手机端消息投递的现行权威：发件队列、收件 inbox、ACK/游标与恢复语义。独立 mobile WS 不复用 desktop WS（roadmap，见 known-issues）；多手机独立游标不在现行实现内。原工单 41/42 审计与实现记录已随 2026-12-04 整理移出当前树，git 历史可查。

## 工单 308 · 发件队列

- 手机主聊天的文字、引用、转写回执与上传进入同一个本机 FIFO。按服务节点、owner、角色、Reality 域和 mobile 来源隔离。独立本地序号、原始 request_id 和 SHA-256 载荷摘要随记录保存。按本地顺序派发，上一条获得服务端受理凭据后可以继续发送。
- 发件队列等待本条消息持久化及会话校验。当前会话的 `/conversation/state` 中，同一 `request_id` 进入 `queued`、`running` 或 `committing` 时，下一条可以派发。各请求独立等待最终回执，受理不代表生成完成。普通生成由服务端按轮处理，后续消息不会改写已经交给模型的输入。后台只读查询和已接管任务沿用原有放行机制。未收到受理凭据时仍等前一尝试结束，未派发条目仍受一分钟期限约束。正文分段与附件卡片按原顺序进入独立展示队列，打字动画不阻塞下一条发送。本机不增加发送节拍定时器；磁盘、会话绑定、网络及后端耗时没有 10ms 的硬保证。
- Android 复用 settings 通道，发件数据存入应用 no-backup 私有目录的原子文件。每台设备最多 100 条、编码后总量 64 MiB。选择器已读取到内存的附件字节一并保存，重启时不依赖临时 URI。非 Android 开发预览只在控制器生命周期内保存。
- 已开始发送的进程中断按结果未知恢复。回包、同 scope realtime/poll、原生信封和 canonical history 可按原 ID 对账。5xx、读超时和不明确的断线保留结果未知状态，不阻塞后续发送，查询只读历史及回执。用户可明确移出本机队列并继续后续消息。无证据时保持未知，即使服务端内存回执已过期。
- 确认后清除待投递记录。旧版无需迁移临时发送列表。回滚至旧版前可先处理待投递项，旧版不会消费新版私有文件。收件的 500 项 inbox、ACK、TTL 和后端三仓契约继续沿用现有实现。
- 观测入口为会话气泡上的投递状态和本机存储错误提示。Android 设备切网、杀进程、后台唤醒与上传混发的实测状态见 known-issues 的工单 308 条目。

## 已实现

- **请求总期限与真实取消**：BackendClient六类HTTP入口共用HttpRequestBudget。打开请求（含HTTPS CONNECT）最多10秒，认证/打开/请求头/正文共享总期限；普通HTTP20秒、聊天120秒、上传180秒，其他方法保留各自timeout。可取消的收件请求和写请求使用独立连接，取消收件不影响发送与上传。普通 GET 可复用连接，单个请求超时或断开后，新请求改用新池，同池其他读取按各自期限结束后再关闭旧池。切网时关闭当前读池，旧请求的迟到错误不会关闭新池。保留用户代理和 VPN 选择。
- **连续前台收件**：正常收件 wait=25、limit=50。切网或收件失败后先发不等待新消息的 poll，空收件箱也能确认在线，成功后恢复长轮询。成功后100ms让出事件循环再补下一页，无固定5秒空档；失败1/2/4/8/16秒退避。history与首次收件并行，经既有身份/出现次数对账。pause/resume、连接变化、网络变化切换receive epoch，旧回包及finally不能覆盖新任务。
- **网络恢复**：原生MobileNetworkObserver观察默认网络，150ms合并可用/丢失/能力/路由变化；只在网络归属、可达性、传输类型或DNS/路由/代理/MTU改变时恢复，忽略纯带宽/信号和重复链路回调，避免取消健康收件。`presence_mobile/network` EventChannel只传递递增epoch，NetworkStatusService注入ChatController；不传地址、VPN名或凭据，不改AppShell领域状态，不新增权限（复用ACCESS_NETWORK_STATE）。后台同一观察器中断旧relay/poll并缩短恢复等待；没有relay的已退出服务仍依赖系统补偿，不能承诺即时唤醒。
- **完整本机inbox**：复用原pendingMobileEnvelopes，最多500条。前台所有角色的poll信封在seen/UI/服务端ACK前先落盘；request_id、turn_id/id、seq、display_text、artifacts、sticker、完整behavior、voice_available随信封保存。后台也保留空正文的附件/贴纸信封，不额外生成空通知。
- **非删除交接**：新增peekPendingMobileEnvelopes，只有当前scope/epoch已接纳到页面状态之后才调用ackPendingMobileEnvelopes，以origin+owner+charId及精确id+seq确认。迟到peek不删除信封，进程重开可读；确认写盘失败保留错误。legacy consume方法保留旧ABI，新页面不再使用。页面状态接纳不是逐像素绘制确认；已确认后的历史恢复仍由后端canonical history负责，不宣称手机离线完整历史库或跨重启exactly-once。
- **平台通道期限**：收件相关设置/落盘/peek/ack调用8秒期限，后台服务running只读查询2秒后降级为false；不改变等待用户操作的文件选择/权限对话框。
- **后台失败补收**：收到signal但回源失败，保留待补收标志，单worker按1/2/4/8/16/30秒（上限30）退避，成功清除；网络变更/服务销毁使旧代失效，连接恢复时立即补拉。401/403等终止型凭据错误不持续刷请求。15分钟alarm保留为漏signal/非驻留服务补偿，不作为前台轮询节拍，也不承诺Doze下硬期限。
- **后端确认与入队顺序**：19176cc修复ACK safe_write_json(False)仍成功；异常向上传播，不返回ok=true；重复ACK幂等。mobile durable mirror在其他通道的网络发送/动作ACK前持久化，其他通道相对顺序和fanout_failures保留。共享单消费者、seq、TTL、身份与HTTP字段不改。

## ABI与数据边界

新增settings方法：

- `peekPendingMobileEnvelopes({origin, owner, charId}) -> List<envelope>`：非删除读取；只返回归属匹配且可重放的信封。
- `ackPendingMobileEnvelopes({origin, owner, charId, items:[{id, seq}]}) -> remainingCount`：只删除该scope内精确匹配项；无前缀删除，不删除新到达/其他角色/其他节点的信封。
- `stashPendingMobileEnvelopes`从只暂存外角色扩展为完整inbox写入，嵌套Map/List正确转JSON。容量满或写盘失败时不推进后端ACK。原key、legacy SharedPreferences、已有cursor/seen与consume ABI兼容。

inbox数量/上限继续由既有getBackgroundPollStatus的pendingCount/pendingLimit在能力检查页只读显示；失败沿pendingHandoffError/mobileError与lastBackgroundError观测。没有新增服务端台账或第二份业务真值。无新增Flutter可见文案或设置开关，故不新增本地化key。

## 三面与调用链

管理面：未引入运营开关/服务端持久状态，继续使用client_channels与relay设置；mobile effective_state仍只代表活跃TTL，不等同于页面已读。投递分阶段时延/淘汰统计是后续观测缺口，未伪装完成。桌面：只读比对，v0.1 WS、动作权限、连接槽和HTTP不变。

链路：request_id/session冻结 → 生成/工具 → critical持久化 → mobile先入队 → relay/HTTP → 本机完整inbox → UI对账 → 本机精确确认；后端ACK只证明本机已持久接收，不证明已读。保留origin/owner/char隔离、seq排序、角色stash、去重、TTL、取消代际与fallback。未知发送结果保持原request_id，不自动执行有副作用的重试；锁屏/支付/辅助点击授权与确认保留。

## 验收与限制

证据日志保存在 `build/review/mobile-delivery-audit/`（ignored）。失败注入先证实CONNECT和媒体正文卡住、ACK假成功与慢通道顺序，再修复。Flutter与Android、后端最终数量与构建结果见工单42及质量文档；不将历史审计的实验通过误写成真实手机已修。

未连接真机/未安装/未部署服务器，真实V2Ray模式与开关/切节点、Wi-Fi/流量、Doze/OEM后台、真实模型首字/整条p50/p95待验收。独立WS与token流式、独立多设备游标、跨后端重启的持久request receipt仍不在本期完成范围。
## 发送队列期限与取消（原工单 55，现行规则）

仅尚未调用 chat/upload 的 queued 消息从 queued_at（旧快照回退 created_at）起计一分钟，满一分钟转 expired；排队消息长按可取消为 cancelled。两者均退出自动发送与 100 条有效队列容量，聊天仍保留原内容、附件和失败标记，只有明确手动重试才重新排队并刷新 queued_at。已经调用接口的 sending/outcomeUnknown 不按此期限丢弃。派发与取消通过原子状态比较竞争，迟到准备不能发送已取消的旧尝试。恢复时先淘汰过期积压再派发，不补发。Outbox v1 的 expired/cancelled 仅为本机状态；旧包不识别新状态，回退旧包前应先处理待投递项。防回归测试：`test/chat_recovery_upload_test.dart`、`test/mobile_outbox_deadline_test.dart`、`test/chat_interaction_regression_test.dart`（见 AGENTS.md 聊天发送回归约束）。

## 未知结果、跳过与后续继续（原工单 50/54，现行规则）

本机按顺序发送 queued 条目，保留失败/未知原记录但不再阻挡后续：用户确认后可持久化 skipped（保留原 request_id 接收迟到回复），或在本机移除。每次发送尝试最多等待 120 秒，超时只结束本机等待、释放发送槽，不取消远端执行，原请求不自动重发；迟到 HTTP 成功及 WS/poll/history 仍按 scoped request_id 对账。失败消息旁可直接重试；未知显示查询回复入口；413/422 等需改载荷的消息打开处理方式，不展示无效重试。错误重试按 status_code 区分：401/403 处理授权后可手动重试，413/422 要改载荷。手动查询回复仍以补读已有消息为主，不能保证查到所有执行结果，也不能把未知请求重新执行作为恢复手段。

对话页时钟打开「连接与待发消息」。只有用户正文、缺少正式回合编号和回复的历史记录显示「暂无回复」，这一标记不判断请求是否送达。长按可从本机移除，移出队列也会隐藏同一请求的无回复历史。隐藏标记随本机发件队列保存，按节点、用户和角色隔离，优先用请求编号匹配，旧记录缺编号时用日期、时间、正文及附加信息的摘要匹配。收到完整回复后仍显示该回合。仅有分钟的历史记录按原日期和分钟定位，跨日重读沿用该时间。

## 跟随、阅读位置与等待反馈（原工单 50/52，现行规则）

`ChatScrollController` 管理 following、可见锚点与 scope reset；`AnchoredChatList` 以真实消息 ID + 可见 y 为锚，center 双向 sliver 重设原点。阅读意图只从真实拖动及其惯性改变：向历史移动立即停止跟随，向最新移动到 80px 范围恢复；发送落盘成功后显式恢复跟随。本地请求等待与分段揭示的 typing 投影为同一个可见气泡，本地等待最多 120 秒（与发送尝试同一期限），超时/暂停收束为 uncertain 并保留既有详情入口；此计时不重发、不取消后端任务、不证明远端 running。

## 失败重试与正文清理（原工单 56/57，现行规则）

失败/未知且仍有原载荷的消息以失败标记提供显式重发：停止旧观察、生成新请求 ID、复用原用户气泡，保留输入区的新草稿及附件/引用；请求仍在执行时不可重复提交。气泡下不展示投递状态说明文字，排队长按取消与连接头像的诊断入口保留。本机原发送正文不再被同 request_id 的历史回声覆盖。历史消费清理末尾 writer footer：两端兼容旧服务器返回的末尾尾注（先去尾部空白，支持紧贴 `>` 的 speaker 及仅尾注的空正文），普通正文引用与结构化关联键保持有效。手机反馈提前到成功入队，刷新/重启不恢复旧失败气泡；投递记录保留供诊断与晚到结果核对。
