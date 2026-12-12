# PK-23B · 手机接收专属订阅配置

A 已独立验收，本分支 feat/pk23b-subscriber-lease 从本地 A 9edde6e 创建。开工重新核对 GitHub main e438d1c、open PR 0；A 与主分支不修改。仅本地实现 B2/B4，不发布、不安装、不读取现有服务端配置或真人记录。B1 及合同在后端，B3 仅合成验证，真实配置、设备与后台到达须另行确认。

权威合同：PresenceKit/docs/contracts/three-repo/mobile-relay-bootstrap.md。本仓仅实现消费者。
- [x] B2a 登录/开启时异步触发，不等待网络，限制频率；只有 HTTPS + 当前有效手机 Reality 会话，绝不跨源或跟随跳转。
- [x] B2b 仅接收服务端授权的订阅配置；密钥入 Android 加密存储，按安装、后端、owner、角色、凭证及会话隔离。过期断开、禁用/撤销/身份切换立即失效；迟到响应不提交。
- [x] B2c 托管配置优先，只有服务器明确允许 legacy 才可沿用同作用域手填。未配置、失败、不匹配及旧版本不明确授权时走现有安全补偿，不删除存量设置。
- [x] B4 端口、域名、HTTPS、会话、响应体、令牌和时效边界；无真实密钥/消息进入测试、日志、界面；不修改后台队列/ACK/主动触发方式。
- [x] 合成跨角色、跨实例、过期、限频、失败回退、真实控制器与原生测试；独立标注真机和真实中继未测。更新既有文档指针。

## 本地交付与证据（仅 B2/B4）

- 9f4e102：profile_appearance_controller.dart:59/64、app_shell.dart:302、settings_actions.dart:83。成功绑定后异步通知原生；恢复前台、显式开启可再取。只传本次 Reality 会话与身份，不把 Android 存储的后端凭证绕回 Flutter。profile_appearance_controller_test.dart 验证挂起请求不阻塞账号角色绑定，角色更新、撤销、owner 不符与 HTTP 不提交授权。
- c1d61bc：RelayLeaseManager.kt:34/75/86/116/174。按安装、origin、当前账号、角色、凭证及会话区分；同会话请求合并，失败 30 秒、成功最长 5 分钟抑制重复，短租约提前到期。密文经 Android Keystore 写入及回读校验后才激活；持有密文不等于授权，冷启动需重新取得当前会话。迟到响应/已过期/切换/拒绝不可再订阅，不以旧手填覆盖授权撤销。
- c1d61bc：RelayLeaseContract.kt:30/56/96/123/145，严格校验 HTTPS 与公开订阅 origin、响应边界、到期和作用域；发信端秘密与后台队列、ACK 和去重不改。MobileRelayConsumer.kt 禁跳转，状态日志不含订阅 URL 或原始异常。三个既有协议页仅给后端权威合同指针。
- Flutter 分析零项；定向 72/72；全量 677 通过，1 个原有手机使用 FastAPI 端口用例跳过。Android DevDebug 原生定向测试 34/34，含原通知栏 25、RelayLeaseTest 6、RelayLeaseTransportTest 3。仅回环 TLS 夹具固定使用 JDK provider；临时证书、私有信任库均测试结束销毁，不改系统信任。核对独立 HTTPS 配置 GET 和 SSE GET，Bearer 不混用、不转发会话、302/404/超长响应回退。PK23B_SYNTHETIC_CONTRACT 指向同批后端 e484914c TestClient 三态合成响应，已通过原生解析；不提供夹具时该单项跳过。
- B3 仅合成两套身份、跨角色/凭证/会话与当前端点验收。真实两实例、真实凭证订阅 ACL、真机 Keystore、后台熄屏到达、OEM、重启和划掉 NOT RUN。未安装、未发布、未访问生产。生产须先备好 HTTPS、已授权 mobile chat 会话与专属订阅凭证，不会从发布密钥自动生成。

- B4 复核：RelayStreams.open 对托管目的地只取一次地址快照，所有结果必须是可接受公网地址，空答案或混有私网拒绝订阅。受管流使用 OkHttp 4.12 的独立 Dns 与连接池，禁代理、重定向、自动重试，按原域名执行默认 TLS 验证；附加订阅头之前还复核实际连接地址、租约及本次连接未发送。合成 DNS 快照测试 + 真实环回 TLS/SSE 通过。仅受管流改变；手填仍受显式 legacy、原信任和 HTTPS 密钥限制。
