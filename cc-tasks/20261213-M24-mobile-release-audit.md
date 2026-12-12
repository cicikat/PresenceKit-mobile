# PK-M24｜手机候选独立回归与修复工单

## 边界及基线（2026-12-13，均为本机记录）

- 仅本地隔离 clone，工作分支 audit/mobile-24-night；原 checkout 及其暂存/未暂存文件不动；不联网更新、不发版、不改服务器、不读手机/摄像头/真实信箱、不开真机权限、不触发模型。只使用合成数据、回环和离屏环境。
- D:/ai/Emerald-mobile：main == 本机 origin/main == 29a0284（2.0.2+93）。本地 release/mobile-v2.0.3 = 0fbf972（2.0.3+94）；仅把此提交当发布基准，本次未验证线上 tag、签名和商店包。
- PK23-mobile 缓存 github/main = e438d1c；相对 0fbf972 增量 55 文件（+2720/-1996，PK21 任务与 PK22 消息球）。本地候选 da9800b 相对 e438d1c 增量 77 文件（+4857/-771）。含 baa5648 单等待、4dbdd04 静态 HTML/暗色、9af46fd 显式使用概况、9edde6e 通知条 A、da9800b 托管订阅 B。候选虽仍标 2.0.3+94，不代表发布安装包已有这些改动。
- 以下先写预期并复现，只有在 da9800b 跑出确定失败后才改对应代码；附证据区分“已修”“未复现”“未验证”。不迁移未授权能力、不改变跨端/后端接口或提升权限。

## 分单清单与验收

1. P0 使用概况：仅在已授权且可见的手动会话中采样。验证按系统通知“停止”后、onDestroy 前窗口；锁屏切换和通知关闭不得再发采样事件，停止回执一次，不重启。
2. P1 消息球：主开关选择不等于已生效。复核已迁移用户在撤销通知条频道/清掉凭据后 Sticky 重建；没有允许显示的主服务时不得再启动悬浮窗，原授权及未迁移兼容不扩展。
3. P1 托管断线：检查已连上时的 15 分钟保底闹钟是否挡住断开超过阈值后的回源。验证只留一个闹钟、到期后可提前回源、重连不多开、停用不复活。保留凭据及原有 ACK 语义。
4. P1 新用户：会话缺少 owner 的服务端明确错误，检查首发前是否被错误引导为离线及角色页露出内部码；区分角色撤销与网络故障，验证不会把原消息偷偷改投。只改经证实的手机显示/交互，不在客户端伪造开场或创建身份。
5. P1/P2 回归：弱网、过期/重试、任务卡单例和回执；ChatScene 单等待，窄屏/暗色/长文滚动，聊天与创作空间的静态 HTML；系统通知授权返回、停用和历史偏好、托管断开/回源与使用授权撤销。先跑现有入口再补缺口。静态 HTML 不支持脚本、WebView 或 Three.js。
6. 离线 Flutter pub get、gen-l10n、定向红/绿、全量 test 及 analyze；Android DevDebug Robolectric 合成断线、权限与服务生命周期，记录实跑项、跳过项及环境限制。提交按红测与施工分段；本地打 git bundle 并 verify。真机、华为保活、后台网络实效、真实模型与生产凭据另列未验。

## 红测证据（基线 da9800b，未改产品代码）

- Robolectric API 28，MobileLifecycleRegressionTest：6/6 红。点系统“停止”到框架销毁前的模拟窗口，捕获 [started, tick, tick]；关通知后触发解锁事件捕获 [started, tick]。证明会再发采样信号，不能据此推断发生真实采集或上传。
- 已迁移并保留消息球偏好，在关闭主频道、移除登录凭据两种情况下，Sticky 重建均返回 START_STICKY，而非 START_NOT_STICKY。
- 连接中断且已跨过 60 秒阈值，Robolectric 闹钟仍延迟 900000 ms；另一个用例中，pauseConsumer 取消后迟到的回源回调重新排了闹钟。
- Flutter 中模拟会话绑定返回 owner_scope_unavailable，首发已入待处理、实际 /mobile/chat 调用 0 次，界面仍给出“当前连不上服务器”。本机后端 core/session_scope.py::_owner_id 确认该码对应未配置 owner；修复应只呈现可行动信息，无需改变授权或重试。
- 原样通过：320×568 暗色下聊天和创作空间长 HTML 实际拖动到底并关闭，320px ChatScene 的查询离线→确证失败单卡显示。
- 补查 ProfileSettingsContent：角色页直接显示 owner_scope_unavailable；在 320×568 选择较长导入角色名，测试字体下横向 RenderFlex 溢出 382 px。两项独立红测，保留点击切换与原始角色 id。

## 交付与验收

- 2fc01b9 固定工单；0a1f0b4 / 1627269 红测先于修复；原先已通过的预览/单卡只增强回归覆盖，未替换渲染器或另写收件通路。
- b8a0ad4：使用概况计时器及屏幕事件走同一授权/可见性检查。停止先收回 lease、清除计时器并只通知一次，不等 Android 销毁；消息球在迁移后的重建、显示及提醒路径复用主通知闸门。未迁移偏好保持兼容。
- 399f876：同一 PendingIntent 区分“订阅仍连接的保底”与“断线后的补拉”。阈值达到后合成闹钟从剩余 900000 ms 改为 1000 ms，重复触发只保留一个，重连恢复 15 分钟保底。暂停、停用和旧轮次不得重排；没有加闹钟权限、拉长保活或让中继发送正文。阈值不是到达承诺，系统调度和网络退避仍会延迟。
- 3d83b00：首发、详情和角色页对明确的 owner 缺失提示服务端管理员配置，不把 503 当离线，不替管理员写配置；320px 长角色名省略显示且能点选第二个角色，回传实际 char-b。无跨端协议、偏好存储或权限变化。
- 518fad6：Android 全量首跑发现旧通知去重夹具仅绘制通知、没有启用/登录/运行，也要求进入补偿，与新增停用保护矛盾。改为已登录且获授权的正常服务生命周期，原有断言全部保留；补查暂停时既不重排也不重写通知。没有为测试放宽产品闸门。

### 离屏命令和结果

1. Flutter 既有 SDK 与离线缓存：`flutter --no-version-check pub get --offline --enforce-lockfile`、`flutter --no-version-check gen-l10n`、`flutter --no-version-check analyze --no-pub`，无分析问题。
2. `PRESENCEKIT_PROTOCOL_FIXTURES` 指向后端 tests/protocol_fixtures/v1，`flutter --no-version-check test --no-pub --reporter expanded --concurrency=2`：682 过、0 败、1 默认跳过（需指定 FastAPI 端口）。包括弱网/丢回执、原请求去重、任务单卡离线与确证失败、单等待、320px 暗色手势滚动、通知返回/撤销/停用、权限关闭与停采后的迟到结果。
3. 补测该 1 项：从本地后端 1335a0fe 取纯源码和公开夹具到临时目录，`PK14_MOBILE_CHECKOUT` 指向本副本，`python -B -m pytest -q -p no:cacheprovider -s tests/test_phone_usage_flutter.py`：1 过。只在 127.0.0.1 运行 FastAPI，Flutter 真实 HTTP → 近期/周用量只读工具→暂停及撤销。与默认跳过的是同一条，不额外重复计数。
4. Android 在 android 目录使用已缓存的 API 28 Robolectric jar，`JAVA_TOOL_OPTIONS=-Drobolectric.offline=true -Drobolectric.dependency.dir=<缓存目录>`，`PK23B_SYNTHETIC_CONTRACT` 指向同一隔离后端生成的临时 JSON；`.\gradlew.bat --offline --max-workers=2 --console=plain :app:testDevDebugUnitTest`：115 过、0 败、0 跳过（含 8 项新生命周期测试）。补足托管投影使用 tests.test_pk23b_mobile_relay 的合成 backend 夹具依次取得 managed、到期 disabled、移除夹具文件配置后 legacy 的 TestClient 响应，附 now/grantEnd；该合成导出检查另 1 过。TLS/SSE、回源拉取/ACK 和调度用例分开验证，不等同真实运营商网络端到端测量。

### 未证范围

没有在真机或鸿蒙验证权限页、实际 UsageStats、系统窗口、锁屏消息、Doze、保活或生产环境托管订阅。未测试真实模型、付费请求、生产凭证和正式安装包；没有伪造开场，也不证明后端首段开场交付。本工单不改型号支持、不打开任意脚本/Three.js、不发布、不部署。
