# 82 应用内隐藏悬浮窗

- [x] MainActivity.kt:51、OverlayVisibility.kt:5、MessageEdgeWindow.kt:111、FloatingBubbleService.kt:173。主页面可见时隐藏消息球和聊天浮窗，退到后台恢复，核对位置、关闭及服务启动顺序。
- [x] MessageEdgeTest.hideExistingAndNewWindowsUntilLastActivityStops 已添加。Kotlin 单独编译通过，模拟 View 的 JVM 显隐、重叠生命周期与注销检查通过。无跨端影响。
- [ ] Dev 单元测试未完成，Gradle 缓存锁只读，独立缓存重试未运行到测试。
- [ ] 未连接设备，待实机从桌面和悬浮球打开应用，按 Home，检查显隐和点击。