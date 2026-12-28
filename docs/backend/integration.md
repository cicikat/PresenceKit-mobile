# 后端集成（手机端接入说明）

连接与账户中的全局模型路由使用 persona 权限，手机端只读展示当前方案（`GET /settings/model-routing`），切换请前往后端管理面板；角色卡独立绑定优先。

> PK-23B：订阅配置与撤销以 [后端手机订阅合同](https://github.com/cicikat/PresenceKit/blob/main/docs/contracts/three-repo/mobile-relay-bootstrap.md) 为准。手机不持有发布密钥；下发失败只走原补偿收取，不要求用户手填。

> 本篇只记手机端的接入方式、鉴权与本机行为。接口字段与跨端契约的权威在后端：三仓总账 [`PresenceKit/docs/contracts/three-repo/`](https://github.com/cicikat/PresenceKit/tree/main/docs/contracts/three-repo)，精确 REST schema 以后端 `/openapi.json` 为准，安全模型见 [`PresenceKit/docs/modules/security/security.md`](https://github.com/cicikat/PresenceKit/blob/main/docs/modules/security/security.md)。本篇不再复制接口目录与字段表（2026-12-04 删除轮：原接口清单及 2026-09~11 逐工单集成记录已移出当前树，git 历史可查）。
> mobile channel 的消息结构、poll/ack 与 behavior 映射见 [mobile-channel.md](../protocols/mobile-channel.md)。

## 连接方式

默认：

```text
http://127.0.0.1:8080
```

插线调试：

```powershell
adb reverse tcp:8080 tcp:8080
```

脱线调试：

- 在 App 后端节点里填电脑局域网 IP，例如 `http://192.168.10.154:8080`。
- 对 RFC1918 私网 IPv4 和 Tailscale MagicDNS `*.ts.net` HTTP origin，App 会要求用户明确确认，并只保存确认过的精确 origin。
- 公网 HTTP origin 会直接拒绝；公网节点必须使用 HTTPS。
- 后端需监听 `0.0.0.0:8080` 或对应网卡地址。
- Windows 防火墙需允许手机访问 8080。

## 鉴权

访问凭证不再内置于 Flutter 或 Android 原生代码。首次启动时由用户手动填写，使用隐藏输入框；Android 通过 `BackendSecurityPolicy` 将 admin/relay token 写入 `AndroidKeystoreCredentialStore`，并在每轮后台请求前经同一策略读取。legacy `SharedPreferences("yexuan_memery", MODE_PRIVATE)` 只作为一次性迁移来源，普通节点/owner 设置仍保存在其中。

owner/user id 不再硬编码，改为在「后端节点」设置对话框中填写（与 backend base URL 同一个弹窗），保存到本机 `SharedPreferences`（`getOwnerUserId`/`setOwnerUserId` method channel），默认空字符串。仅支持 `[A-Za-z0-9_-]` 字符，与后端 `safe_user_id()` 校验规则一致。

访问凭证缺失时，前台请求、聊天加载、后台轮询、文件上传和屏幕上下文上报均不会启动。

后端节点请求前会校验 origin：

- 允许 `https://`。
- 允许 `http://127.0.0.1`、`http://localhost`。
- 允许 `http://100.64.0.0/10` Tailscale 地址。
- 允许用户明确确认过的 RFC1918 私网精确 IPv4 和 Tailscale MagicDNS `*.ts.net` HTTP origin。
- 拒绝公网 HTTP origin，即使用户曾确认过也不会发送访问凭证。
- 拒绝带 userinfo、query、fragment 或路径的 origin。
- 前后台请求均关闭自动重定向；`3xx` 不会绕过 origin 校验。

### Scoped token（SEC-AUTH-2）

后端鉴权已从单一 admin secret 升级为多 token + scope 分层（后端侧完整设计见后端 security 文档）。本 app 使用 `mobile` profile，签发方式：

```text
POST /auth/tokens {"label": "mobile-main", "profile": "mobile"}
```

`mobile` profile 的 scope 集合：`chat`、`state.read`、`memory.read`、`activity`、`persona`、`sensor.write`（不含 `hardware` / `admin` / `ws.*`）。手机是最易丢失的设备，丢机不泄露危险模式开关、settings 写权限、硬件控制；端点与 scope 的完整定义以后端 security 文档为准，本仓不复制。旧的 admin secret（legacy-admin）仍等价 `admin` scope，可以继续使用，但不建议——系统设置里的 token 输入弹窗已提示优先使用 `emt_` 开头的 mobile profile token。

Token 明文只在创建/轮换时返回一次；吊销、轮换均走后端 `/auth/tokens/*`（admin scope），操作手册见后端 security 文档。

后端错误语义：

| 状态码 | 含义 | 手机端表现 |
|---|---|---|
| 401 | token 无效 | `backend_client.dart` 提示「token 无效，请检查系统设置里的 token」 |
| 403 | token 有效但 scope 不足（detail 含所需 scope） | 前台提示「token 权限不足：{detail}」；后台 `MobileNotificationService` 记为 `token scope insufficient` 并停止对同一 token 的重试，避免刷后端审计日志/触发 429 |
| 429 | 该来源 401 失败次数过多，被临时限流 | 提示「认证失败过多，来源已被临时限制，稍后再试」 |

`GET /system/data-path` 需要 `admin` scope，mobile token 预期拿不到；能力检查页把这一项的 403 渲染成中性状态「无权限（mobile token 预期行为）」，不算故障，其余端点的 403 仍按上表当作需要回后端仓修表的错误处理。

## 本机会话 scope（consumer current）

手机本机 Reality 会话角色按后端节点 origin + owner 持久化，与管理面/其他端 `active_character` 分离；资料页切换不再写全局 active。发现入口是 `GET /auth/whoami` 的 `capabilities.session_scope="v1"`；缺失或非 v1 时本地 `session_scope_unsupported`，禁止发送、禁止静默走 live active。

绑定：`POST /v1/sessions` body `{char_id, domain: reality}`，权威是返回的不透明 `session_id`。后续 `POST /mobile/chat`、`POST /upload/ingest`、`GET /chat/media/{sha256}`、`GET /chat-log/dates|{date}`、`GET /chat-log/stats/calendar`、`GET /chat/turns/{turn_id}/reasoning` 带 `X-Presence-Session`。chat/upload 仅在有 session 时 mint `request_id`（`req_` + hex 微秒），并绑到同一条失败气泡；手动重试与 `session_not_found` 重绑都复用该 ID，不另开一轮。202 `in_flight`、503 `execution_outcome_unknown`、超时都标失败保留原气泡，由用户用同一 ID 再试；不当成功回复。404 `session_not_found` 清 grant 后用同一 `request_id` 重绑一次；403/404 角色错误 fail-loud。无 session 的旧 chat-log 仍可带 `?char_id=`；有 header 时不再附 query。

本地 `SessionScope` 仍冻结 origin/owner/char/generation，用于回包归档与媒体缓存。poll/ack cursor 仍是 origin+owner；前台对其它角色条目 stash pending 后再 ack。后台通知标题优先信封 `char_id` 的分槽备注名/头像，点击只打开 App 做 catch-up，不切换本机会话、不改其他设备 active。Dream 独立域，不复用 Reality session。真机与真实后端联调仍 observe。协议细节见 [mobile-channel.md](../protocols/mobile-channel.md)。

## 手机消费的接口面（分组索引，不复制 schema）

完整端点、字段与状态机以三仓总账和后端 `/openapi.json` 为准；下表只列手机实际消费的分组与本机调用方，便于定位代码：

| 分组 | 主要端点 | 本机调用方 |
|---|---|---|
| 主对话 | `POST /mobile/chat`、`/mobile/activate`、`/mobile/deactivate`、`/mobile/poll`、`/mobile/ack` | `services/api/chat_api.dart`（经 `backend_client.dart` 门面） |
| 历史与媒体 | `GET /chat-log/dates`、`GET /chat-log/{date}`、`GET /chat-log/stats/calendar`、`GET /chat/media/{sha256}`、`GET /chat/turns/{turn_id}/reasoning` | ChatController / ConversationCalendarController |
| 单轮删除与停止 | Session-scoped `/conversation/state`、turn delete、execution stop | `ConversationControl` → BackendClient；长按确认删除、输入区停止；final-only，无恢复 API/UI（恢复是 desktop profile 专用） |
| 后台查询 | `executions[].background`、`recent_results`、`history_revision` | 按当前会话和请求编号解除发送等待，历史变更主动补读。暂停保留已发送的输入，删除整轮才隐藏。 |
| 上传 | `POST /upload/ingest` | ChatController.uploadFiles |
| Dream | `GET /dream/capabilities`、`GET /dream/scenarios`、`GET /dream/state`、`POST /dream/enter|chat|exit|wake|resume`、`GET/PATCH /dream/settings`、`GET /dream/worlds`、`GET /dream/presets` | DreamController（`services/api/dream_api.dart`） |
| RPG 梦境 | GET `/dream/rpg/state`、`/dream/rpg/transcript`，POST `/dream/rpg/turn`、`/dream/rpg/corrections` | DreamRpgController 与 BackendDreamRpgApi |
| 活动与群聊 | `/activity/reading/*`、`/activity/gomoku/*`、`/activity/chess/*`、`/activity/dream_seed/*`、`/group/*`、`/group/{id}/dream/*` | BackendClient；字段以三仓总账为准 |
| 花园/日记 | `GET /garden/state`、`GET /diary/list`、`GET /diary/{date}` | GardenController / DiaryController |
| 创作空间 | `GET /spaces`、`GET /spaces/{id}`、`GET /studio/library`、`GET /studio/self-item` | StudioController（`services/api/studio_api.dart`） |
| 记忆与动向 | `GET /memory/{user_id}/mid-term`、`GET /memory/{user_id}/episodic`、`GET /moments/today` | MemoryController（`services/api/memory_api.dart`） |
| 传感器 | `POST /sensor/realtime`、`POST /sensor/push`、`GET /sensor/behavior/status`、可选独立 `POST /sensor/ambient` | DeviceController / 原生服务；ambient 字段见 [sensor-event-protocol.md](../protocols/sensor-event-protocol.md) |
| 生活记录 | `GET /life-records/capabilities`、`POST /life-records/sync`、列表/详情、`GET /life-records/observability` | LifeRecordsService → native channel；契约见后端 life-records 文档 |
| 财务 | — | （2026-12-10 工单 D 已删除） |
| 手机自动化 | `POST /phone_control/step`、`GET /phone_control/status`、`POST /phone_control/debug/start` | PhoneControlService / 能力检查页；契约见 [phone-control-protocol.md](../protocols/phone-control-protocol.md) |
| 推送设备 | `/mobile/push/devices/self`（PUT/DELETE）、`/mobile/push/devices/status`、`/mobile/push/message`（精确 ID/seq 读取，不推进共享 ACK cursor） | FCM 接入；见 [mobile-channel.md](../protocols/mobile-channel.md) |
| 密码保险箱 | `GET/POST /vault/credentials`、`POST /vault/credentials/{id}/reveal`、`PATCH/DELETE /vault/credentials/{id}`、`GET /vault/requests/pending`、`POST /vault/requests/{id}/cancel`（全部要求 `admin` scope） | `services/api/vault_api.dart` → VaultController / 设置页「密码保险箱」；契约见后端 `docs/contracts/three-repo/credential-vault.md` |
| 设置与诊断 | `GET/PATCH /settings/prompt-assets`、`GET /system/data-path`、`GET /system/meta-mode`、`GET /status`、`GET /characters/active-info`、`GET /lorebook`、`GET /jailbreak-entries` | 资料页 / 能力检查诊断（`services/api/settings_api.dart`） |
| 语音 | `POST /transcribe`、`POST /tts/synthesize` | VoiceService / 播放链路；转写语调关联见 mobile-channel |

## 数据流注意点

- 手机主对话走 `/mobile/chat`；桌面端保留 `/desktop/chat`。两者复用 Reality Chat Pipeline，手机端不直接读写后端 `data` 文件。
- 主对话历史与桌面端一致，只走 `/chat-log/*`。接口由后端负责适配真实数据目录，手机端不再回退旧短期记忆路径。
- Dream 使用 `/dream/*` 独立状态与对话接口；移动端 Dream 消息不混入主对话列表。
- 自然和剧本模式从状态读取场景卡、章节与收集摘要，场景选择和节奏控制走 POST `/dream/chat`。跑团要求能力列表含 rpg、rpg.available 为真且选定剧本。通过 `/dream/enter` 进入，按 dream_id 拉取记录，角色与主持人分别提交，共享事件两侧可见。退出直接调用 `/dream/exit`，梦册通过 `/dream/archive` 及其详情只读回放。
- 跑团请求复用原始请求体和 request_id，忙时短暂等待后仅重试一次。版本冲突先刷新再由玩家确认。部分恢复或会话异常时仅可查看。接口以当前后端 admin/routers/dream_rpg.py 为准，后端 rpg-dream-client-guide.md 顶部的暂停维护说明已过期，待维护者同步。
- Reality Prompt Assets 严格使用 `/settings/prompt-assets`；手机在入梦准备区通过 `/dream/settings` 修改世界层、记忆、感知与清明偏好，世界书与破限由管理端维护。手机对 prompt-assets 只提供当前项选择与启停，不提供条目 CRUD；Dream 设置只提交修改字段，读取兼容旧 `jailbreak_preset`、写入使用 `jailbreak_presets`，本场梦境中禁用编辑。
- 跨来源消息身份：`POST /mobile/chat` 返回 persisted `turn_id`（可空）与传输 `msg_id`（非空）；有 persisted turn_id 时两者相等，否则 `msg_id` 为 minted transport，不得当作 reasoning turn_id。`GET /chat-log/{date}` 条目可带 `turn_id` 与 `media_refs`（kind/filename/sha256/availability）；手机历史对账有身份时只按 turn 匹配，旧无 ID 仍 clock+正文 fallback，不发明 ids。思考只用明确 `turn_id` 读 `GET /chat/turns/{turn_id}/reasoning`，沿用 mobile Bearer，不调用 admin 全局归档；发送/附件回复前占位，canonical turn_id 到达后读取。显示开关与默认展开为本机偏好。
- 聊天媒体：`GET /chat/media/{sha256}`（chat）按 sha256 读取仍可恢复的原图/原文件；非法指纹 422，不可恢复 410，不返回磁盘路径。`POST /upload/ingest` 只回 `media_refs`。手机 `BackendClient.downloadChatMedia` 进程内缓存；本机 attachments 优先。生活记录源图生命周期不变（见 native-capabilities）。
- 聊天产物 `artifacts[]`：完整 payload、下载/预览路径和 scope 见 [mobile-channel.md](../protocols/mobile-channel.md)；手机解析并渲染文件卡片（ChatArtifact），生成图（kind=image）复用 ChatImage 全屏缩放与系统保存器。手机当前对活动类结构化产物只按协议消费，不在此复制正文。
- 附件格式（原工单 331）：`POST /upload/ingest` 支持 CSV/TSV、XLSX、PDF、PPTX、JSON/JSONL、YAML、HTML、XML、日志及常用代码文本，TXT/MD/DOCX 与既有图片、语音入口继续保留；后缀校验不依赖操作系统上报的 MIME。单文档 5MB、图片 10MB、单文档不与图片混传、正文 50 万字符上限。文档内图片/图表/扫描页无自动视觉识别；全无文字返回 422 `document_needs_ocr`，容器超限 422 `document_container_too_large`，无效/加密/空正文返回 `file_parse_failed`。旧 DOC/XLS/PPT 需要转换。
- `/mobile/chat` 的同步回复与 mobile durable queue 使用同一 `turn_id`/`msg_id`。手机请求不启用 desktop stream，但 durable mirror 不因 live origin 为 mobile 而取消。Flutter 前台同时解析 `msg_id` 和 `turn_id`，并将两者注册到 `_synchronousAssistantReplyIds`，使 poll 去重命中；旧后端或无 id 消息仍使用短时内容指纹兜底。
- 前台由 Flutter 每 5 秒轮询主动消息并直接写入会话流；后台中继只实时推送 signal，Android 收到后立即 poll 拉取正文。中继断线 1 分钟后由 `AlarmManager` 每 15 分钟补偿一次；中继 SSE 保持连接时也每 15 分钟执行一次安全 poll，限制单个 signal 丢失造成的队列滞留。
- 前后台共用 legacy `SharedPreferences("yexuan_memery")` 中的 `lastAckedSeq`，由 native `MobileDeliveryStateStore` 单写。poll 带 `after=<lastAckedSeq>`；消息先进入会话/通知消费管线并 merge `seenMobileMessageIds`，然后 ack，ack 成功后才推进本地游标。ack 失败会让下次重收，客户端依靠 `message.id` 去重。Cursor 作用域是 origin+owner；角色切换不重置。
- 后台写入的 pending 是带身份 envelope，不是正文数组。Flutter 通知打开走 `consumePendingMobileEnvelopes`；无身份旧条目消费时丢弃。MissingPluginException / PlatformException 仍尝试正式历史刷新。
- 主动消息正文不经过中继服务器；中继 signal 只包含 `id`、`seq`、`user_id`、`timestamp` 和 `signal`，正文与 behavior 由受鉴权的 `/mobile/poll` 返回。
- `/mobile/poll` 队列现在是有 TTL、容量上限的非销毁式补偿副本；前后台消费后通过 `/mobile/ack` 推进共享游标，不再把队列当作实时双写消费路径。
- 前台首次连接、切换节点、恢复或通知打开时，先加载正式聊天历史，再以非动画方式 catch-up durable queue；后续实时 poll 仍按正常气泡 reveal 展示，但服务端时间戳超过 15 秒的批次一律原子静态追加。历史与 queue 同时命中的同步回复按现有 `msg_id` / `turn_id` / 内容指纹去重。
- 主动消息可以带 `behavior` metadata，手机端只消费 metadata，不自己定义触发规则。
- 保险箱填写请求以非消息事件（`type: "credential_request"`，正文为空）进入同一 poll 队列：手机端按 `credential_request_id` 去重、按 `expires_at` 丢弃过期单，不渲染为聊天气泡，随队列 seq 一并 ack；前台立即弹出预填对话框，队列中已有的待填单在保险箱页顶部以卡片呈现。明文只出现在提交请求体与主人点「查看」后的 reveal 一次性响应中，不落本地存储、不进日志。
- 屏幕上下文当前是实时上下文，不应被手机端直接长期记忆化。独立上传开关默认关闭；原生采集层会先过滤敏感页面。
- `/upload/ingest` 与其他后端请求一样附带 `Authorization: Bearer <token>`。
- 生活记录归属（原工单 288）：生活记录能力、上传、分页、识别重试请求携带 char_id；控制器随当前角色切换；原生离线队列以服务地址、owner、角色三项区分，任务保存创建时角色，后台同步继续使用该角色；旧无角色归属队列保留并停止自动上传，不能在切角色后认领给新角色。
- 聊天背景与外观偏好属于本机设置，不进入后端接口：经 `presence_mobile/settings` 的 `pickChatBackgroundImage`、`getChatAppearance`、`saveChatAppearance`、`deleteChatAppearance` 与 `getAppearancePrefs` / `setAppearancePrefs` 管理，Android 保存在应用私有目录。`nightSilent` 仅为兼容字段，不再抑制通知；`proactiveRate` 未暴露（后端无对应调度消费者）。
- 后端核心在 `PresenceKit` 仓库（通常与本仓库同级）。手机端只通过 HTTP 接口交互，不直接读写后端数据文件。

## PK-22 本地消息提醒

手机端消息悬浮球只消费现有投递：FCM 首报或原生后台已接收的普通消息。无新增后端/管理面板开关、网络请求、桌面联动或服务端存储。屏幕文字上传仍需独立授权并走原有 /sensor/realtime 链路。

## 气泡心情

POST /v1/chat/moods 使用 chat 与 X-Presence-Session。读取传 turns（最多 64 个稳定轮 ID），返回 rows 和 palette。写入传 turn、服务端 anchor、version、op、emoji（空串撤销）。409 刷新，conversation_changed 的 mood 只刷新当前态，断线重读。无锚点不操作。
