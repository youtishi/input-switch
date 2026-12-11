# 开发与打包 / Build and development

在 macOS 上准备支持 Apple Silicon 与 Intel 的 Xcode 工具链。项目没有第三方运行时依赖。

```sh
swift test -Xswiftc -warnings-as-errors
./scripts/build.sh
```

打包会生成通用的 `dist/Input Switch.app`、ZIP 和 `SHA256SUMS`。静态检查包括签名、架构、最低系统版本、应用图标和许可证，不安装、不启动应用，也不修改登录项。

本地迭代可指定新目录，避免覆盖同版本的旧包：

```sh
INPUT_SWITCH_DIST_DIR="$PWD/dist/local-check" ./scripts/build.sh
(cd dist/local-check && shasum -a 256 -c SHA256SUMS)
```

从源码生成的包用 ad hoc 签名，不是经过 Developer ID 签名或 Apple 公证的发布包。发布前应在干净的源码树重新构建，并单独验证最终要分发的产物。

## 改键范围

- 每次变更前确认唯一的实体键盘、匹配的设备身份和当前映射。冲突或系统结果无法确认时停止，不覆盖第三方映射。
- 同一进程只会在能够验证设备与原服务状态时恢复重连。部分无序列号的设备在拔插或重启后需要重新选一次；切换 USB / 蓝牙连接时按不同的连接处理。
- 发生异常退出时，恢复记录不会被自动认领。「恢复」会先保存关闭；原服务仍在时按原身份回滚，确认原服务已经消失时仅清理失效记录，不写入新设备。
- 不要同时运行多个改键工具。系统改键接口不提供原子比较交换，因此仍不能保证与其他工具同时改写时的行为。

运行时配置只保存在 `~/Library/Application Support/Input Switch/`。其中可能有键盘序列号；公开提报问题时，不要附完整设置、恢复记录、系统路径或实际设备标识。项目的本地计划、构建缓存和打包产物不属于源码提交范围。
