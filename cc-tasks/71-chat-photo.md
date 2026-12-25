# 71 无附言图片回显

- [x] 从聊天历史恢复无附言图片。chat_history.dart 的 internalMessagesFromDay 保留图片引用。新增 photo without a caption survives cold history and refresh 在修复前找不到图片行。
- [x] 手机历史合并、附件、接收状态、聊天界面与协议测试共 131 项通过。后端以真实上传、历史和原图下载接口验证，桌面聊天记录和刷新判定 53 项通过。
- [ ] 真机联调手机发图、桌面查看和识图失败回信。
