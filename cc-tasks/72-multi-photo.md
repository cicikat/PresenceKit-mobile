# 72 手机多选三张截图

- [x] 手机 chat_tasks_test.dart 的本机 HTTP 用例确认三份各 512 KiB 的二进制数据只提交一次，文件名、字节、顺序与请求编号保持一致。同组 10 项通过。
- [x] 后端 test_mobile_photo_reaches_chat_and_desktop_history 在旧版复现三张无附言图片写入失败。修复后已验证三图只产生一次回复、单图识别失败仍保留其余描述，三张原图均可下载。
- [ ] 真实设备与生产代理链路待验收。
