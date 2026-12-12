# PK23 · 手机离线文件预览

聊天附件、创作空间内的文件、作品引用和旧式内嵌 HTML 均进入 FilePreviewPanel / ArtifactReader。对旧的 text/plain + .html/.htm 兼容，preview_v1 指明的类型仍优先，未知协议版本不升级为 HTML。

- 本地解析 HTML 结构，只把允许的样式值转为 Flutter 文本、布局和装饰。支持标题、段落、强调、列表、简单表格、基础行列布局、背景色/渐变、边框圆角、边距、对齐和部分 CSS 变量。不是完整浏览器，不运行 JavaScript、Three.js、表单、跳转、动画、外链或资源加载；图片显示替代文字。未引入 WebView、网络客户端、原生桥接、缓存或设备权限。
- 页面壳和 Markdown、纯文本按实际背景设色。HTML 按区块叠加背景再校验对比度，保留能读的自定义配色。样式预览上限 256 Ki 字符、2400 个节点、深度 36，样式表上限 64 Ki 字符和 96 条选择器。超限回退静态阅读文本，超过原有 1 Mi 字符或没有可读内容时保留原有不可预览状态与可用的原件导出。
- 不改变后端协议、桌面端、角色授权、下载路径、跨页版本检查或原件字节。历史内嵌页面没有独立原件时只读。未对原有空间自由设计运行时作变更。
- 回归：flutter test --no-pub test/artifact_preview_contract_test.dart test/chat_artifact_test.dart test/studio_designed_space_test.dart test/flutter_structure_gate_test.dart。包含 320px 真实入口、旧服务器类型、配色、标题与行内样式、外部图片/脚本隔离、长页滚动与用户切换。
