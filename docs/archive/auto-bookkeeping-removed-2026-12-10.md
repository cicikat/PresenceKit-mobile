# 自动记账（330）：实现与现行行为

## 使用入口与边界

生活记录 → 自动记账。先在后端管理面「消息分发与客户端设置 → 服务配置总览 → 自动记账」启用同步，再由用户在手机系统授予通知读取权限，最后开启本机收集。两边默认均关闭。固定范围是微信支付、支付宝、工商银行、建设银行、招商银行的已审计文案；其他渠道或缺失通知可手动记录。

支付通知不是官方账单 API，ROM/支付应用可能隐藏、折叠、延迟或漏发。汇总通知和重连旧通知不补猜。未确认项不会计入流水。退款、转账/还款独立显示；相同金额时间接近只提示疑似重复，不自动吞并两次消费。用户可确认、修正金额/方向/分类/商户、忽略、撤销确认和删除；删除为保留历史的墓碑。不会自动付款、扣库存或向聊天插入消费消息。

## 模块与协议

- Android `finance/`：PaymentParser 独立保守规则，BigDecimal→Long整数分；PaymentNotificationListenerService 独立收集；FinanceStore 私有SQLite；FinanceSync 有界HTTP、回执匹配及退避；FinanceBridge/JobService 只做桥接和后台调度。
- Flutter `finance_service/controller/widgets.dart`：Channel、作用域与迟到结果、既有生活记录风格页面。未往 AppShell/MainActivity 塞业务，MainActivity 只注册一行桥接。
- `presence_mobile/finance`：snapshot、permissionSettings、setEnabled、manual、edit、sync、detail、acceptServer。参数 origin/owner 来自当前可信连接，不含 token、char 或通知全文。
- 正式 API 为 `/finance/capabilities`、`/finance/candidates[/sync|/{id}]`；mobile profile 新增 finance_ingest scope，显式旧 scopes 需管理员补发。完整合同在后端 `PresenceKit/docs/modules/companion/finance-ingest.md`，两仓匿名 fixture 分别为 `tests/fixtures/finance-v1.json` 与 `android/app/src/test/resources/finance-v1.json`。

账本归用户，角色只经后端默认关闭的 character_readable 和 read_finance_records 只读工具查询；不触碰 inventory_log。桌面无原生消费者，复用后端管理页，不新增桌面设置真值。

## 队列、纠错与恢复

`finance_v1.db` 位于本应用私有数据库目录，只保存规范化候选、指纹、不可变操作快照和同步状态，不保存通知原文或凭据。采用最小化持久化，没有另行宣称整库加密。先保存后请求，每个操作ID稳定；超时保持待同步并重发同载荷，不能创建第二笔。用户在离线时修改会保留 desired record，原操作收到回执后再产生下一 revision 的纠错操作，原交易ID一直保留。

收集开关和队列按规范化后端origin+owner隔离，角色切换不另建账本。切账号/后端不发送旧作用域，迟到UI结果丢弃。撤销通知读取后不再采集/上传自动候选，恢复须系统授权；暂停保留未发送项。JobScheduler 是尽力调度，强停/OEM后台限制不承诺实时；打开页面可查看并手动同步。401/403、后端关闭、冲突、断网、限流均不伪装成功。409保留本机记录，用户可采用服务端版本后重新编辑。

服务端 SQLite 同事务保存候选/历史/操作回执；由原 backup-state inventory覆盖。需要备份时按项目现有create/verify/coverage流程，不另写全量复制。回滚先关后端与本机收集，保留数据库后回退330程序提交。卸载会丢失未同步条目，换机前先同步；服务端可分页回取。页面最多展示本机最近1000条，支出统计明确限定缓存中的已确认且已同步 CNY 支出，不冒充完整月报。


## 验证命令

定向：`flutter analyze --no-pub`、`flutter test --no-pub test/finance_test.dart test/life_records_test.dart test/localization_contract_test.dart`、Android `gradlew.bat :app:testDevDebugUnitTest --tests com.presencekit.mobile.FinanceTest`。真实 HTTP 合同（不访问生产）：先在后端运行 `tests/finance_contract_server.py` 起 loopback fixture，再在手机 android 目录运行 `gradlew.bat :app:testDevDebugUnitTest -PfinanceContract --tests com.presencekit.mobile.FinanceBackendContractTest`。历史验收证据（2026-11-16 本机证据、build87 覆盖安装记录）已随 2026-12-04 文档整理移出当前树，git 历史可查；真机支付通知、权限往返、后台/重启仍 NOT RUN，见 known-issues 的 330 条目。

## 工单63：财务队列恢复（2026-11-22）

本机收集关闭或通知读取撤销，只暂停通知自动账目；同步会跳过这些操作，继续发送同作用域的手动账目。暂停项的 operation_id 和载荷保持不变，恢复授权并显式同步后继续原操作。仅剩暂停项时不排后台任务。

断网、HTTP408/429与普通5xx保留退避重试（最长15分钟）；401/403、后端关闭（含上传时503 finance_disabled）、配置/协议问题或异常回执停止后台联网及JobScheduler重排，保留队列与可见状态。用户修正凭据/后端配置后点击页面同步，才重新尝试；开启收集或恢复系统授权不会绕过鉴权失败。409/422只隔离对应记录，其余账目继续；拒绝项编辑后产生新操作，冲突仍需明确采用服务端版本。

无新增功能开关、系统权限或后端HTTP字段；复用snapshot中的sync状态和逐条sync_status观测。后端管理开关仍为唯一effective真值，桌面无原生消费者。CI新增finance-native，范围及证据边界见quality/testing-and-dev.md；合成回归不代表真实支付通知、权限往返、后台/强停/重启或生产验收。
