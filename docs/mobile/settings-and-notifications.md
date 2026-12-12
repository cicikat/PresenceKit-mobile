# 设置与消息通知

## 最短开启路径

先在设置中填好后端节点与访问凭据，再展开「消息通知」，打开开关并允许 Android 的消息通知。
普通通知不需要悬浮窗、无障碍或设备管理员权限。Android 若单独关闭了「消息通知」渠道，需在系统设置中重新允许。

默认开启方式使用已有兼容接收：应用打开时由前台收件，离开应用后由原生服务接收。
没有中继时也会定期检查后端队列，可能有延迟；设备省电、系统后台限制和重启会影响可达性。
常驻服务通知用于后台接收，不代表收到了一条新消息。

「高级：接收方式」保留可选中继与系统推送：

| 方式 | 前提 | 行为 |
|---|---|---|
| 前台收件 | 后端、凭据和当前角色会话 | 应用内收消息，不依赖中继/FCM/悬浮窗 |
| 兼容接收，无中继 | 通知选择开启、后端与凭据、允许后台运行 | 后台定期 poll；不承诺即时送达 |
| 兼容接收，中继 | 上述条件，加合法 ntfy 地址、topic/必要凭据 | SSE 信号唤醒拉取；断线保留补偿轮询 |
| 系统推送 FCM | 安装包 Firebase 配置、Google Play 服务、后端推送配置与设备注册、系统通知权限 | 后台信号触发拉取；状态在高级项展示 |
| 悬浮窗 | 单独的系统悬浮权限 | 可选的本机显示/设备动作，与普通消息通知授权分开 |

FCM 与兼容接收由现有 native 设置互斥。统一开关显示两者任一被选中；关闭会关闭两者。
再次开启默认选兼容接收，高级项可切换 FCM。设置页不把“已选择”当成“连接成功”：权限未开、凭据缺失、
FCM 注册/配置不足分别显示原因。保存失败会保留/回读已确认值并提示重试；恢复前台时重新读权限。

## 消息悬浮球

在「设置 → 消息通知」里打开「消息悬浮球」。首次授权后返回再打开。点球回到聊天，拖动松手吸附到就近边缘；常驻通知可停止。停止后不自动重开。选用此球时暂停 Android 系统会话气泡，普通消息通知仍走原通道。关闭消息通知同时关闭球。

权限被收回或前台服务被中断时，先检查系统通知与悬浮权限，再打开应用查看「消息悬浮球」状态，必要时点重试。部分华为设备可在「应用启动管理」中允许后台活动。前台服务不替代收信链路，若消息本身未送达，球无法提前提醒。

已移除开发者诊断、手动注入测试行为及试读屏幕入口。真实的「上传屏幕文字」仍由用户单独开关，不是启用悬浮球的条件。

## 手机使用

在权限页展开「手机使用」。默认关闭。「全部」经确认后启用本地回顾、周月统计、当前角色按需读取和主动候选。首次在系统中允许查看使用情况；继续切换应用感知需允许可见通知。拒绝或取消不会打开其他权限。单独打开 Android 使用权限不等于允许给角色分享。

只看系统报告的前台活动，不读后台进程表或屏幕内容。「全部」默认分享类别，不上传应用清单、原名或包名。要区分同一类别的应用，在「分项设置 → 分享范围 → 指定别名」为本机最近识别的应用起名。系统不可见、敏感应用和多窗口歧义不会据此推断名称。

「切换应用时继续感知」是本次会话的状态。可从常驻通知停止；关闭感知、退出任务或手机系统终止后不会自行拉起。未运行时开启「回来时回顾」只能在返回时补看。锁屏、失联及过期记录不表示当前使用。关闭「全部」停用本机采样并撤回授权；清理统计和别名请用「清除本机统计并停用」。亮屏、截图、无障碍、悬浮窗及通知收信仍各自独立。

## 设置盘点与作用域

下列为现行消费者的分组清单；接口公共定义仍以后端三仓合同为准。手机本地开关不是后端总开关。

| 设置/入口 | 状态与作用域 | 消费者/依赖 |
|---|---|---|
| 节点、访问凭据、owner、中继 | 已实现，本机连接 | ConnectionController、原生 BackendSecurityPolicy；节点/身份切换走既有失效流程 |
| 消息通知、FCM | 已实现，本设备偏好；FCM 注册绑定当前角色 | NotificationSettingsController、ProfileSettingsMethods、FcmPush、MobileNotificationService |
| 语言、日夜主题、日常/梦境布局、颜色预设 | 已实现，本机显示 | LocaleController、ThemeController、布局场景；不改变角色权限 |
| 个人名字/头像/签名、字体/界面字号 | 已实现，本机个人资料/显示 | PersonalizationController、共用排版与头像组件 |
| 角色备注名/头像、日夜背景、聊天字号、时间/头像显示、工具活动/思考显示与透明度 | 已实现，本机外观 | ProfileAppearanceController、ChatScene、him/you_message；思考显示仅呈现已收到字段，不授权读取未开放的后端存档 |
| 贴纸接收、语音自动播放 | 已实现，本机偏好 | CapabilitySettingsController → chat_receive；仍需要后端实际发送对应内容及设备可播放 |
| Dream 上下文、边界、清醒模式、世界层、世界书/预设 | 已实现界面及既有后端请求 | DreamController、Dream 设置 API；由后端保存与解释，手机不另算生效权限 |
| 屏幕按需观察 | 已实现，本机开关与系统能力 | ScreenObservationSettings、ScreenObservationClient；需无障碍/后端请求，开关开不等于系统权限已授予 |
| 屏幕上下文上传 | 已实现，本机选择 | DeviceController、原生采集；需无障碍与后端连接 |
| 光线/运动/使用状态采集 | 已实现，本设备授权 | AmbientPermissions → AmbientSensors；采集许可与后端角色触发策略分开 |
| 手机环境触发主动行为 | 已实现后端策略入口 | PhoneAmbientSettings；按 configured/effective/reason_codes 展示，仍受角色自主活动与设备上报影响 |
| 系统通知/悬浮/无障碍/步数/设备管理员/省电权限 | 已实现，系统授权与只读状态 | NativeDevicePermissions；能力检查页观测，系统控制入口引导授权 |
| 保险箱 | 已实现入口，后端状态 | 既有 Vault controller/API；本次不改变主从与权限语义 |
| 消息悬浮球 | 手机本地可选，默认关闭 | 消息通知、悬浮权限、原生前台服务 |
| infoStrip、proactiveRate 旧偏好 | 无运行消费者/频率后端未接入 | 不提供可编辑控件；保留旧序列化兼容，不标记为有效功能 |

未进行无关删除：旧偏好字段、ABI、兼容存储与历史文案键保留。进一步退役应单列删除 brief，连同相关守卫和文档核查。

## 验证边界

控件与 MethodChannel 回归可验证选择回读、权限拒绝、保存失败和接收方式切换；不能证明设备熄屏、
OEM 省电、真实中继或 FCM 注册/到达。设备重启后的后台恢复仍是已知边界，见 `../known-issues.md`。

### Android system chat bubble (Android 11+)

Under message notifications, enable **System chat bubble**, then allow bubbles for
PresenceKit in Android's notification settings or from the conversation
notification. The existing push or compatibility receiver must already be on.
Android and the launcher decide whether to show, keep or dismiss the bubble.
The fallback is a regular notification if Android doesn't display bubbles; if
Android blocks notifications entirely, neither form can appear.

The bubble only carries a generic new-message alert and one **Open chat** action.
It does not put role names, message text, parameters or tool output into the
shortcut. It never opens itself. **Quiet bubble updates** lets an existing bubble
notification update without repeating its alert. Visible animations are
controlled by Android. No overlay permission is needed for this feature.
