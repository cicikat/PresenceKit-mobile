# 梦境 28 · 手机端结构复验

- [x] 8f634e4（#41 前）单跑 dark routing，同样在 notification_settings_test.dart:402 找不到「梦境设置」。未改动设置。
- [x] dream_controller.dart 与 dream_library_controller.dart 分别 619 和 366 行，dream_models.dart 与 dream_catalog.dart 分别 618 和 72 行。四文件 dart analyze 无问题。
- [x] Windows 隔离 Flutter 3.32，flutter test --no-pub test/dream*.dart（逐文件展开）41 过。加 flutter_structure_gate_test.dart 与 notification_settings_test.dart 后共 57 过、3 败，剩余超限仅 chat_controller.dart 677 行与 chat_outbox.dart 661 行，另有上述既有设置失败。未改门限，无跨端影响，未验真机。
