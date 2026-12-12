# 设置与消息通知

## 最短开启路径

**登录 → 允许通知 → 通知栏已开**。新安装登录后，只需同意 Android 的通知授权。如果系统已授权，不必重复确认。打开「设置」即可查看「通知栏」，不必展开其他模块。常驻条显示当前角色的名称、已有头像与状态，点按回到聊天，不展示正文。

关掉「通知栏」会同时停止常驻条、后台收信、可选悬浮球和气泡，不影响在应用里看消息。拒绝授权、停用通知渠道、未登录或服务未运行时，主开关显示未生效；点它可以进入相应系统设置、登录或重试。也可以点「取消开启」撤回尚未生效的选择。不需要悬浮窗、无障碍、设备管理员或 ADB。

升级时，旧系统推送或兼容接收任一已启用才保留开启选择；旧用户两者都关闭或无记录不自动开启。保存失败后回读，读不到就显示未知。能力检查只读展示已保存的选择、服务状态与收信方式；前台显示正在使用的应用内接收和离开后的预选路径，不把已有配置说成正在连接。

## 内部实现（无需手动选择）

| 场景 | 方式 |
|---|---|
| 应用可见 | 有权限、凭据和开启意向时提升原生服务并保留静默常驻条；原生收件暂停，仅 Flutter 前台收件。 |
| 切入后台，已有有效订阅授权 | 仍由原服务订阅 SSE 唤醒，正文走鉴权拉取。断线后退回补偿轮询。 |
| 切入后台，无可用中继 | 立即拉取一次，之后通过系统定时补偿。目标间隔 15 分钟，不保证准时。 |
| 已有 FCM 注册 | 保留注册信息，迁移后停用本机 FCM 提醒和补正文，避免同一消息经两条链路先后提醒。 |
| 手动关闭 | 取消补偿、使在途轮次失效并停止服务。保留手填存量，清除临时订阅授权。 |

手机只向已登录的 HTTPS 后端请求[专用订阅配置](https://github.com/cicikat/PresenceKit/blob/main/docs/contracts/three-repo/mobile-relay-bootstrap.md)。服务器明确允许旧路径时，才会读取原设备、账号、角色和连接对应的存量设置。失效、拒绝、格式不明、请求失败或仅 HTTP 的后端都回到周期收取，不擦除存量、不跟随重定向、不通过 HTTP 发送订阅密钥。切换身份、停用和到期时立即撤下旧订阅。后端必须预先配置独立的只读订阅，手机不创建账号或派生发布密钥。

## 消息悬浮球

在「设置 → 通知栏」里打开「消息悬浮球」。首次授权后返回再打开。点球回到聊天，拖动松手吸附到就近边缘；常驻通知可停止。停止后不自动重开。选用此球时暂停 Android 系统会话气泡，普通消息通知仍走原通道。关闭通知栏同时关闭球。

权限被收回或前台服务被中断时，先检查系统通知与悬浮权限，再打开应用查看「消息悬浮球」状态，必要时点重试。前台服务不替代收信链路，若消息本身未送达，球无法提前提醒。

已移除开发者诊断、手动注入测试行为及试读屏幕入口。真实的「上传屏幕文字」仍由用户单独开关，不是启用悬浮球的条件。

## 手机使用

在权限页展开「手机使用」。默认关闭。「全部」经确认后启用本地回顾、周月统计、当前角色按需读取和主动候选。首次在系统中允许查看使用情况；继续切换应用感知需允许可见通知。拒绝或取消不会打开其他权限。单独打开 Android 使用权限不等于允许给角色分享。

只看系统报告的前台活动，不读后台进程表或屏幕内容。「全部」默认分享类别，不上传应用清单、原名或包名。要区分同一类别的应用，在「分项设置 → 分享范围 → 指定别名」为本机最近识别的应用起名。系统不可见、敏感应用和多窗口歧义不会据此推断名称。

「切换应用时继续感知」是本次会话的状态。可从常驻通知停止；关闭感知、退出任务或手机系统终止后不会自行拉起。未运行时开启「回来时回顾」只能在返回时补看。锁屏、失联及过期记录不表示当前使用。关闭「全部」停用本机采样并撤回授权；清理统计和别名请用「清除本机统计并停用」。亮屏、截图、无障碍、悬浮窗及通知收信仍各自独立。

## 设置盘点与作用域

下列为现行消费者的分组清单；接口公共定义仍以后端三仓合同为准。手机本地开关不是后端总开关。

| 设置/入口 | 状态与作用域 | 消费者/依赖 |
|---|---|---|
| 节点、访问凭据、owner、存量中继 | 本机连接；无日常中继编辑入口 | ConnectionController、原生 BackendSecurityPolicy；节点/身份切换走既有失效流程 |
| 通知栏 | 本机选择与实际生效分开；旧 FCM 信号停用 | NotificationSettingsController、ProfileSettingsMethods、NotificationBar、MobileNotificationService |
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

本地合成验证不等于熄屏、OEM 省电、真实中继或真机消息到达。设备重启后请手动打开应用。Android 14+ 可能允许用户划掉常驻条，不用 ADB 规避。参见 [已知问题](../known-issues.md)。

### Android system chat bubble (Android 11+)

Under Notification bar, enable **Chat bubbles (optional)**, then allow bubbles for
PresenceKit in Android's notification settings or from the conversation
notification. The notification bar must be active.
Android and the launcher decide whether to show, keep or dismiss the bubble.
The fallback is a regular notification if Android doesn't display bubbles; if
Android blocks notifications entirely, neither form can appear.

The bubble only carries a generic new-message alert and one **Open chat** action.
It does not put role names, message text, parameters or tool output into the
shortcut. It never opens itself. New bubble opt-ins enable quiet updates together with the bubble. Visible animations are
controlled by Android. No overlay permission is needed for this feature.
