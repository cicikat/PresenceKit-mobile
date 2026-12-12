# PK23 · 手机使用与作品预览

基线：PresenceKit-mobile main e438d1c；保持 PK14 的角色隔离、明确同意与撤回。

- [x] A. 原先离开即暂停、无持续采样、只接受闭合区间，未声明类别的应用被跳过。已通过 Android UsageStatsManager、可选 UsageSamplingService、UsageWindow 处理；锁屏、停采、撤权、离线与过期不声称正在使用。Android 5 套 16 项通过。
- [x] B. 手机使用提供「全部」主入口，解释本机统计、回顾和当前角色读取/主动范围，系统使用权限单独批准；默认关闭，可关闭、可细分。不自动打开截图、无障碍、悬浮窗，不上传清单、原名或包名。phone_usage_test 覆盖 320px、取消、授权、停用与角色隔离。
- [x] C. 创作空间及聊天共用离线静态 HTML 预览，只按白名单绘制 Flutter 控件，禁用脚本、联网和宿主/存储桥接。4dbdd04，预览相关 35 项通过。
- [x] D. 4dbdd04 按实际背景校验正文、Markdown、HTML 与原文的对比度，不冲掉可读配色。
- [x] F. 发消息只保留一处等待省略号，移除发送圆圈；气泡可点开详情。chat_single_wait、delivery_studio_memory_regression、chat_interaction_regression 25 通过。
- [x] E. 设备外验收：Flutter 全量 672 通过、1 跳过，analyze 无问题；该外部端口用例另由 PK21B 的 test_phone_usage_flutter.py 启动隔离 FastAPI 实测，与 test_phone_usage.py 共 7 通过。Gradle :app:testDevDebugUnitTest --tests '*Usage*' 共 16 通过（Robolectric API 28 与合成事件）。
- [ ] 真机待验（本次未要求安装）：切至普通应用、锁屏、Android 13 通知授权、14/15 前台服务限制、厂商结束后台以及权限撤销。不是后台进程清单，不读真实使用或消息，不装机、不推送、不发版。

原生采样如需可见前台服务，仅由用户在应用可见时启用；声明用途，允许明确停止，不借悬浮窗、开机广播或后台拉起规避限制。
