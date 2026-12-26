# 74 梦境四模式能力发现与扉页入梦准备区

> 状态：`observe`（手机端实现及回归已完成，真机与真实后端联调未运行）
> 优先级：`high`
> 依赖：无（75、76 的前置；与 77 的设置迁移项收尾对齐）
> 并行关系：可与 `77-settings-scope-cleanup.md` 并行施工（先留接口，待本单合入后由 77 撤下系统设置里的旧入口）
> 范围：`Emerald-mobile` Flutter 端；后端接口均已存在，不修改后端

## 背景与目标

手机端当前只能裸调用 `POST /dream/enter` 进入默认 `sandbox` 模式，无法发现后端已支持的梦境模式和剧本，也无法在入梦前直接选择玩法参数（目前被埋在系统设置底部）。

本单把梦境扉页（`DreamEntrance`）升级为可按后端能力动态呈现的**四模式入梦准备区**，并固定保留「心镜模式」UI 位置，避免后续加功能时推倒重排：

1. **自然模式（`sandbox`）**：无剧本、按设定与世界层自由入梦，立即可用。
2. **剧本模式（`scenario`）**：拉取已有剧本列表选择 `script_id` 入梦。
3. **RPG 模式（`rpg`）**：由 `GET /dream/capabilities` 门控，复用剧本 `script_id`，会话主界面由 `76-dream-rpg-mode.md` 承接。
4. **心镜模式（`mirror`）**：基于现实对话感受随机生成梦境 / 角色写剧本（待做）。**本单只预留完整对齐的卡片/槽位 UI 位置**，不发起无效请求，不放误导性的可点击「进入」按钮，不暴露工程术语。

视觉保持既有 4 套排版与 `shaders/dream_flow.frag` 轻量渲染方案，**不引入 3D 或完整 Live2D**。

## 契约与边界

- 能力发现：`GET /dream/capabilities`（返回 `supported_modes`、`rpg.available`、`rpg.contract_version` 等）；未知未来模式静默降级为不可用，不影响其他模式。
- 剧本列表：`GET /dream/scenarios`（供剧本模式和 RPG 模式选择已有 `script_id`；手机端只选不编）。
- 入梦：`POST /dream/enter`，按所选模式发送 `char_id`、`dream_mode` 和（需要时的）`script_id`；防御性校验返回的 `dream_id`、`dream_mode`、`script_id`。
- 玩法级参数：`world_layer`、`memory_access`、`boundary_level`、`lucid_mode` 走既有 `GET/PATCH /dream/settings`（仅影响下一场梦，本场进行中不可改）。
- 提示词/作者侧参数（`jailbreak_presets`、`enable_dream_lorebook`、`scenario_injection_mode`）不在本单准备区暴露，归后端管理面板（见工单 77）。
- 文案规则：全部新增可见文案同步写入 `lib/l10n/app_zh.arb` 和 `lib/l10n/app_en.arb`，执行 `flutter gen-l10n`；主界面禁止出现 `sandbox`/`scenario`/`rpg_kp`/`script_id` 等内部字段或调试状态。

## 任务清单

### M1：接口与模型扩展
- [x] 在 `lib/models/dream_models.dart` 新增 `DreamCapabilities`、`DreamScenarioOption`（保留未知字段容错，解析失败不影响默认自然模式）。（`lib/models/dream_models.dart`）
- [x] 扩展 `DreamState` 解析 `dreamMode`（`json['dream_mode']`）、`dreamId`（`json['dream_id']`）、`scriptId`（`scenario.script_id` 或 `rpg` 会话信息）。（`lib/models/dream_models.dart`）
- [x] 在 `lib/services/api/dream_api.dart` 增加 `loadDreamCapabilities()`、`loadDreamScenarios()`，并扩展 `enterDream(...)` 支持可选 `dreamMode`、`scriptId`（仅在传入时写入 body，保持兼容）。（`lib/services/api/dream_api.dart`）
- [x] 在 `lib/controllers/dream_controller.dart` 管理能力列表、剧本列表、当前选中模式与待选剧本状态（`selectedMode`、`selectedScriptId`），切换角色/节点时清理并重新发现，避免跨角色串台。（`lib/controllers/dream_controller.dart`）

### M2：四模式扉页与「心镜」预留槽位
- [x] 改造 `lib/widgets/dream_widgets.dart` 的 `DreamEntrance`（拆出 `lib/widgets/dream_entrance_panel.dart`），以一致的网格/卡片结构呈现四种模式：**自然 / 剧本 / RPG / 心镜**。
- [x] 自然模式选中即可入梦；剧本模式展示后端返回的剧本列表（无剧本/加载失败时给出自然语言空态与重试，不阻塞自然模式）；RPG 模式在 `capabilities.rpg.available == true` 时开放选择剧本并交由工单 76 的路由/状态承接，未开放时显示温和不可用说明。
- [x] **心镜模式预留槽位**：与其余三模式等高对齐、视觉克制（如「敬请期待」/「筹备中」轻标签），选中时显示一句日常语言简介，禁用入梦按钮，不报错误、不发请求。
- [x] 在入梦准备区内置可折叠的「下次入梦偏好」入口，承载 `world_layer`、`memory_access`、`boundary_level`、`lucid_mode`；加载失败时不影响直接按默认配置入梦。

### M3：回归与文档
- [x] 补充单元测试与组件测试（`test/dream_modes_entry_test.dart`、`test/dream_regression_test.dart`）：18/18 passed；`flutter analyze` 无问题。
- [x] 更新 `docs/known-issues.md` 中「Dream 设置未与桌面全量对齐」相关描述。
- [x] 更新 `docs/backend/integration.md` 中 Dream 消费端点分组（补 `GET /dream/capabilities`、`GET /dream/scenarios`）。

> 状态备注：代码与自动化已通过，待真机连接真实后端验收四模式发现与入梦（`observe`）。

## 预期涉及文件

- `lib/models/dream_models.dart`
- `lib/services/api/dream_api.dart`
- `lib/controllers/dream_controller.dart`
- `lib/widgets/dream_widgets.dart`
- `lib/widgets/dream_scene.dart`
- `lib/l10n/app_zh.arb`、`lib/l10n/app_en.arb`
- `test/dream_regression_test.dart`（及新增测试）
- `docs/backend/integration.md`、`docs/known-issues.md`

## 验收方式

- `flutter gen-l10n`、`flutter analyze` 通过。
- 梦境相关单测与 widget 测试通过（如开发机仍触发回环故障，需在交付中显式注明 `not-run` 与原因）。
- 四种模式槽位在窄屏（360dp）与浅/深色、四套排版下整齐无溢出；心镜槽位视觉和谐且无无效请求。
- 既有的自然模式入梦、发言、挽留、退出、梦境簿不回归。
- 真机连接真实后端验收四模式发现与入梦（完成前保持 `observe`/`partial`）。

## 明确不在本单范围

- `scene_card` 交互卡与剧本进度/收集册（见工单 75）。
- RPG 双通道会话、修正与归档回放（见工单 76）。
- 系统设置旧入口移除与全局模型路由清理（见工单 77）。
- 后端心镜模式生成与角色写剧本实现。
- Live2D / 3D 渲染（后续若做立绘氛围，另单评估差分 WebP + 原生呼吸动效）。
