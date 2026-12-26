# 75 梦境交互场景卡、剧本进度与收集册

> 状态：`observe`（手机端实现及回归已完成，真机与真实后端联调未运行）
> 优先级：`medium`
> 依赖：`74-dream-modes-entry.md`
> 并行关系：可与 `76-dream-rpg-mode.md`、`77-settings-scope-cleanup.md` 并行施工
> 范围：`Emerald-mobile` Flutter 端；后端 `scene_card` / `scenario` / `galleries` 已存在，不修改后端

## 背景与目标

后端 [dream_observability.py](file:///d:/ai/Emerald-presence/admin/routers/dream_observability.py) 和 [scene_cards.py](file:///d:/ai/Emerald-presence/core/dream/scene_cards.py) 已经为梦境返回 `scene_card`（地点、时间、随身状态、可点击选项、`can_save`）、剧本图投影（`scenario.graph`、`pace`、`ending_state`）和 `galleries`（收集册）。手机端目前完全忽略这些字段，导致梦境体验退化成普通换皮聊天。

本单在不增加重型图形负担的前提下，把这些后端已有玩法接上，让自然模式（带世界卡场景）和剧本模式真正“有交互、有推进感、有收集感”。

## 契约与边界

- 读取：`GET /dream/state` 返回的 `scene_card`、`scenario`、`galleries`、`symbolic_anchors`、`flow_entries`（均按可选字段解析，兼容旧后端缺失）。
- 对话回包：`POST /dream/chat` 返回的 `scene_card` 与 `msg_id`（优先用回包更新场景卡，避免多一次等待）。
- 场景卡操作：`POST /dream/chat` 支持：
  - `choice`：`{"dream_id": ..., "choice": {"id": ..., "token": ..., "turn": ...}}`（仅用于 `action="send"` / `"state"` / `save`；`action="fill"` 只填入输入框，不发请求）。
  - `pace`：`{"dream_id": ..., "pace": ...}`（`set(body) == {"dream_id", "pace"}`，严禁混入 `message` 或 `choice`）。
- 安全与 UX 边界：
  - 不缓存/重放过期 `choice.token`；遇到 `409 dream_choice_expired` / `dream_change_rejected` 时静默刷新状态并给出简短日常提示。
  - 玩家界面禁止出现内部 `stage_id`、`control_version`、`blocked_ids`、token 或调试统计数字。
  - 复用 `lib/widgets/dream_book.dart` 展示收集册/回放入口，不另造第二套梦境档案体系。
  - 文案同步维护 `app_zh.arb` 与 `app_en.arb`，执行 `flutter gen-l10n`。

## 任务清单

### M1：模型与 API 扩展
- [x] 在 `lib/models/dream_models.dart` 新增 `DreamSceneCard`、`DreamSceneChoice`、`DreamStatusItem`、`DreamScenarioProgress`（解析 `graph`、`pace`、`ending_state`）和 `DreamGalleryItem`（防御性解析，未知字段/结构异常时返回空而非崩溃）。
- [x] 扩展 `DreamState` 挂载可选 `sceneCard`、`scenario`、`galleries`、`symbolicAnchors`；扩展 `DreamChatResponse` 解析可选 `sceneCard`、`msgId`、`dreamId`、`saved`。
- [x] 在 `lib/services/api/dream_api.dart` 增加 `submitDreamChoice(...)` 与 `changeDreamPace(...)`，严格遵守后端精确字段集校验。
- [x] 在 `lib/controllers/dream_controller.dart` 增加场景卡动作处理（防连点、过期刷新、填入草稿回调）与节奏切换方法；退出/切换角色时清空 `sceneCard`。

### M2：轻量交互 UI（纯 2D Flutter）
- [x] 新建 `lib/widgets/dream_scene_card.dart`，以契合既有四套排版的轻量卡片呈现 `chapter` / `location` / `time`、随身状态行和 `choices` 按钮组（含 `can_save` 存档按钮）。
- [x] 将 `DreamSceneCard` 嵌入 `lib/widgets/dream_scene.dart` 对话流底部/可收起条，确保软键盘弹出时不遮挡输入栏、不挤压正文阅读区。
- [x] 新建或扩展折叠面板展示剧本进度（章节位置、节奏切换、结局状态）与 `galleries` 收集册摘要，入口可与 `dream_book.dart` 联动。
- [x] 将 `symbolic_anchors` 以克制的氛围标签融入既有 `DreamStateStrip` / 折叠标题，不堆叠工程指标。

### M3：测试与文档
- [x] 新增/补充 `test/dream_scene_card_test.dart`：解析兼容（缺字段/畸形字段）、`fill` 不发请求、`send`/`state`/`save`/`pace` 请求体精确字段、`409` 过期恢复、禁用重复提交。
- [x] 回归既有 `test/dream_book_test.dart`、`test/dream_regression_test.dart`、`test/dream_appearance_test.dart`。
- [x] 同步更新 `docs/backend/integration.md` 与 `docs/known-issues.md`。

## 预期涉及文件

- `lib/models/dream_models.dart`
- `lib/services/api/dream_api.dart`
- `lib/controllers/dream_controller.dart`
- `lib/widgets/dream_scene_card.dart`（新建）
- `lib/widgets/dream_scene.dart`
- `lib/widgets/dream_widgets.dart`
- `lib/widgets/dream_book.dart`（如需联动收集册）
- `lib/l10n/app_zh.arb`、`lib/l10n/app_en.arb`
- `test/dream_scene_card_test.dart`（新建）

## 验收方式

- `flutter gen-l10n`、`flutter analyze` 通过。
- 场景卡解析、动作互斥、节奏切换、过期恢复相关测试通过。
- 在四套梦境排版及软键盘展开场景下阅读流畅、按钮不裁切、不冒充角色发言。
- 无后端 `scene_card` / `galleries` 时自动隐藏对应区域，不影响普通自然模式聊天。
- 真机连接含世界卡/剧本的真实后端验收（完成前标 `observe`）。

## 明确不在本单范围

- 后端剧本创作/校验编辑界面（保留在管理面板）。
- 角色分叉（`fork`）完整可视化树形编辑器（后续按需另单）。
- RPG 模式（见工单 76）与心镜模式后端生成逻辑。
