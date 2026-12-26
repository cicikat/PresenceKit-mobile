# 76 手机端 RPG 梦境模式接入

> 状态：`observe`（手机端实现及回归已完成，真机与真实后端联调未运行）
> 优先级：`medium`
> 依赖：`74-dream-modes-entry.md`
> 并行关系：可与 `75-dream-scene-card-and-scenario.md`、`77-settings-scope-cleanup.md` 并行施工
> 范围：`Emerald-mobile` Flutter 端；后端 `admin/routers/dream_rpg.py` 与桌面端均已接入，不修改后端

## 背景与目标

后端已落地 RPG Dream 全套接口（`admin/routers/dream_rpg.py`），桌面端 `Emerald-client` 也已完成双栏接入（参考其已归档工单 `68-rpg-dream-client.md`）。注：后端 [rpg-dream-client-guide.md](file:///d:/ai/Emerald-presence/docs/contracts/rpg-dream-client-guide.md#L3) 顶部「暂停维护」注释已过期，以实际路由代码与桌面端实现为准。

本单在手机端接入 RPG 模式的完整会话闭环（进入、恢复、双通道行动、修正、退出、只读归档回放），并针对**手机窄屏**把桌面双栏改为清爽的**分段切换标签（`角色` / `KP`）+ 共享事件流**，不硬塞两列。

## 契约与边界

- 能力门控：消费工单 74 的 `GET /dream/capabilities`；仅当 `rpg.available == true` 且 `supported_modes` 含 `rpg` 时启用入口。
- 进入与退出：
  - 进入：`POST /dream/enter`（`dream_mode: "rpg"`、已有 `script_id`、可选 `entry_reason`；后续如有建团再接 `rpg_party`，本单不自造角色卡编辑器）。
  - 退出：`POST /dream/exit`（硬退、幂等、不等待 KP/角色生成）。
  - **严禁**对 RPG 会话调用 `/dream/chat`、`/mobile/chat`、Reality pipeline 或普通工具。
- 状态与恢复：
  - `GET /dream/state` 识别 `dream_mode == "rpg"` 后读取 `GET /dream/rpg/state`。
  - 恢复：`GET /dream/rpg/transcript?dream_id=<id>&before=<id>&limit=50`，保留 `lane`、`kind`、`correlation_id`；`partial_read == true` 时保留可读项并提示部分恢复。
  - `session_health != "ok"` 或 `uncertain` 时进入**只读恢复态**，禁用提交。
- 回合与修正：
  - `POST /dream/rpg/turn`：`lane` 仅 `character` / `kp`；每次提交生成新的 opaque `request_id`，网络重试复用**完全相同的 body**。
  - `POST /dream/rpg/corrections`：支持 `clarify` / `retcon` / `branch`，沿用 `request_id` 与 `expected_scene_revision` CAS。
- 错误码分支（严格按 `detail.code`，绝不匹配本地化文案）：
  - `RPG_ROUND_BUSY`：短退避后用原 body 重试；
  - `RPG_IDEMPOTENCY_CONFLICT`：停止重试并提示请求冲突；
  - `RPG_REVISION_CONFLICT`：刷新 state/transcript 后由用户重新确认，禁止静默重放；
  - `RPG_DREAM_ID_MISMATCH`：丢弃旧状态并重载；
  - `RPG_SESSION_UNCERTAIN` / `RPG_KP_OUTPUT_INVALID` / `RPG_KP_TIMEOUT` / `RPG_KP_UNAVAILABLE`：保留草稿，进入对应提示或只读态，不自动重试模型。
- 安全与展示边界：
  - 不实现骰子、DC、seed、KP prompt、hidden facts 或第二套剧本格式；`dice_roll_ids` 仅作 opaque ID（不向玩家暴露骰面或调试字段）。
  - 不执行 `<C>...</C>` 控制标记；未知 `kind` 用通用文本渲染。
  - 不消费 `GET /observability/dream-rpg` 到玩家界面。
  - 回放复用 `dream_book.dart` / `/dream/archive` 只读展示，禁止把回放当作可继续会话。
- 架构边界（AGENTS.md）：新建独立 `lib/controllers/dream_rpg_controller.dart` 与 RPG widget，禁止往 `lib/pages/app_shell.dart` 堆状态字段或 Timer。

## 任务清单

### M1：RPG 模型、API 与独立控制器
- [x] 新建 `lib/models/dream_rpg_models.dart`：`RpgSessionState`、`RpgEntry`、`RpgTranscriptPage`、`RpgTurnResult`、`RpgCorrectionResult`、`RpgErrorCode` 映射（兼容未知 `kind` 与扩展字段）。
- [x] 新建 `lib/services/api/dream_rpg_api.dart`（mixin 接入 `BackendClient`）：封装 `loadRpgState`、`loadRpgTranscript`、`submitRpgTurn`、`submitRpgCorrection`。
- [x] 新建 `lib/controllers/dream_rpg_controller.dart`：管理 `session`、`scene`、`entries`、分页游标、当前 `lane`、草稿保留、`in_flight` 幂等请求体缓存、错误码状态机与 `session_health` 只读锁；切角色/登出/退出时完整清理。

### M2：手机端双通道 UI
- [x] 新建 `lib/widgets/dream_rpg_view.dart`：顶部场景摘要与状态提示（不露内部 ID）、`角色` / `KP` 分段切换（默认选中 `角色`，`shared` 条目在两条视图均按时间顺序呈现或独立共享条）、分页加载更早记录、底部按当前 `lane` 提交的输入栏。
- [x] 修正操作入口：长按或条目菜单支持发起 `clarify` / `retcon` / `branch`（提交前展示目标与说明，处理 CAS 冲突刷新）。
- [x] 处理 `partial` 回合（保留已返回条目与失败提示）、`partial_read`、只读恢复态与 `dream_scene.dart` 路由切换（当 `dreamMode == 'rpg'` 时渲染 `DreamRpgView`）。
- [x] 确认 `dream_book.dart` 回放 RPG 归档时按 `lane` / `kind` 正确渲染且保持纯只读不可继续。
- [x] 全部新增文案维护 `app_zh.arb` 与 `app_en.arb`，执行 `flutter gen-l10n`。

### M3：测试与文档
- [x] 新增 `test/dream_rpg_controller_test.dart`：capability 门控、lane 隔离不串栏、`request_id` 重试 body 一致性、`RPG_ROUND_BUSY` 退避重试、`RPG_REVISION_CONFLICT` 不静默重放、`RPG_DREAM_ID_MISMATCH` 重载、`uncertain` 只读锁、禁止调用 `/dream/chat`、`<C>` 标记纯文本安全。
- [x] 新增 `test/dream_rpg_widget_test.dart`：窄屏切换 `角色`/`KP`、草稿在失败后保留、归档回放只读无输入栏。
- [x] 更新 `docs/backend/integration.md`（补 RPG 消费端点）与 `docs/known-issues.md`。
- [x] 建议同步提示：后端 `docs/contracts/rpg-dream-client-guide.md` 顶部「暂停维护」标注已过期（跨仓文档仅作备注或另行同步）。

### 验证依据

- Flutter 静态分析无问题。梦境、路由、设置、聊天恢复、发件箱期限及聊天交互相关 13 个测试文件共 164 项通过。
- 状态恢复与重试见 DreamRpgController.load、_dispatch 和 retryPending。切换身份或退出时，DreamPage 按 bookGeneration 和 dreamId 重建或销毁控制器。ShellSessionActions.wakeFromDream 对跑团直接调用退出。
- DreamRpgView._showCorrectionDialog 使用回合响应中的 round_id，保留本次会话的关联映射。重进后的旧记录若没有目标回合号，不按 revision 推算。梦册只读测试见 dream_book_test.dart。
- dream_modes_entry_test.dart 覆盖能力门控和深色偏好，dream_rpg_controller_test.dart 覆盖冲突、重试、只读与部分恢复，dream_rpg_widget_test.dart 覆盖 360dp 双通道、纯文本、草稿和网络重试。中英文资源已生成。
- 已核对后端 dream_rpg.py、rpg_runtime.py 与桌面 RpgDreamPanel.tsx。复用现有能力和管理端配置，不新增路由开关、设备权限、持久化队列或后台服务。后端指南的过期说明已在 integration.md 标记，未修改其他仓库。
- [ ] 真实后端、手机双通道与退出归档联调（ADB 未发现设备）。

## 预期涉及文件

- `lib/models/dream_rpg_models.dart`（新建）
- `lib/services/api/dream_rpg_api.dart`（新建）
- `lib/services/backend_client.dart`（混入 API）
- `lib/controllers/dream_rpg_controller.dart`（新建）
- `lib/widgets/dream_rpg_view.dart`（新建）
- `lib/widgets/dream_scene.dart`
- `lib/widgets/dream_book.dart`
- `lib/l10n/app_zh.arb`、`lib/l10n/app_en.arb`
- `test/dream_rpg_controller_test.dart`、`test/dream_rpg_widget_test.dart`（新建）

## 验收方式

- `flutter gen-l10n`、`flutter analyze` 通过。
- RPG 控制器与组件测试全部通过，既有梦境测试不回归。
- 真实后端开启 RPG 剧本后完成：进入 → 角色回合 → KP 回合 → 刷新恢复 → 修正（含冲突模拟） → 硬退 → 梦境簿只读回放（完成前保持 `observe`）。

## 明确不在本单范围

- 剧本编辑器、骰子/DC/seed/hidden facts 编辑界面。
- `rpg_kp` 模型路由设置（留后端管理面板）。
- 完整建团人物卡编辑器（`rpg_party`，待确认移动端是否需要后另单）。
- 后端管理面板 `/observability/dream-rpg` 运维视图。
