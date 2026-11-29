# iOS 发布 CI

`.github/workflows/ios.yml` 使用 GitHub 托管的 `macos-26` runner，固定选择镜像内的 Xcode 26.5，并通过 `subosito/flutter-action` 安装 Flutter 3.47.2。工作流同时设置全局 `xcode-select` 和 `DEVELOPER_DIR`，因为 Flutter 原生资源构建可能不继承后者。Fastlane 使用 runner 镜像预装版本，Homebrew 路径由 `brew --prefix` 获取，不依赖自托管机器的工具或 `/usr/local/bin`。

所有 iOS 发布共用 `ios-publish` 并发组，正在进行的构建不会被新提交取消，避免同时计算并上传相同 App Store 构建号。单个 job 最长运行 60 分钟。

推送到 `main` 仍只上传 TestFlight。手动运行可选择 `beta` 或 `production`；后者沿用现有 App Store 审核与发布流程。主 App、App Clip 和两个 Live Activity 扩展的签名及版本校验保持原流程。

TestFlight 的版本为 `pubspec.yaml` 基础版本的补丁号加一，生产发布使用基础版本。基础版本现为 `2.7.1`，下一测试版为 `2.7.2`。App Store 审核通过后不能继续上传同版本测试包；如出现 `90186` / `90062`，应推进基础版本，再重新构建上传。再次发布生产版前也须先将基础版本提高到已获批版本之上。

签名沿用仓库 Secrets：`IOS_ASC_KEY_ID`、`IOS_ASC_ISSUER_ID`、`IOS_ASC_KEY_P8_BASE64`、`IOS_SIGNING_P12_BASE64`、`IOS_SIGNING_P12_PASSWORD`。证书导入临时 keychain，API 私钥仅写入临时文件，结束时清理。私有插件仍使用 `LOCAL_PLUGINS_*` 与 `CARDCIPHER_*` Secrets 拉取。无需自托管 runner 的登录凭据、已有 provisioning profile 或本地 Flutter 安装。

迁移前的失败运行已完成 archive，但在 exportArchive 写入 `.symbols` 文件时失败，并出现 Apple 接口 401；迁移后的导出及上传结果以新的 GitHub Actions 运行记录为准。

Runner 镜像参考：[GitHub macOS 26 软件清单](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-arm64-Readme.md)。更新 Xcode 固定版本前，应确认它仍包含在该镜像中。

## PR 原生回归

`native-checks.yml` 在 pull_request 上执行 macOS Swift 原生检查、无签名 iOS 模拟器首屏/选卡截图和 Flutter 格式/静态分析，独立于 iOS 发布流程。扫码用例使用模拟 HTTP 与认证/定位边界，编译真实共享 Swift 模型、API 与 view model；不读取发布签名密钥，不上传 TestFlight。请求退避与接口配合见 [原生 PRiSM 接口文档](prism-web-integration.md#native-scan-performance-and-prism-request-budgets)。


### Simulator 通知回归

Simulator job 的预算为 45 分钟（包含启动、编译和串行 UI 测试），`xcodebuild` 输出通过 `tee` 实时写入日志，失败仍由 `pipefail` 传播。`testAllServerNotices` 对 `display: none` 的通知验证流程而不要求显示 body；卡片动作使用包含卡片的页面。Toast 位置通过唯一 `page-toast` 标识定位，避免容器与子文本同名导致 XCTest 多重匹配。

`ScanPreview` scheme 关闭 Xcode 自带的屏幕采集（`captureScreenshotsAutomatically: false`，即 `systemAttachmentLifetime = keepNever`）；需要保留的截图由测试自行附加。默认设置会对整个测试方法录屏、并为每一步截图，测试成功后才丢弃，但在方法结束前一直保留。`testAllServerNotices` 在一个方法内对约 90 个通知逐一启动和终止 App，持续 15–23 分钟。2026-11-29 起 CI 多次在该方法进行到 600–1000 秒时失败：此前各步耗时平稳，随后快照与终止在约一分钟内变慢，最终 `Failed to terminate` 或 `does not have a process ID`；失败时所处的通知各不相同，后续测试方法均恢复正常。本机同期也出现 `ScanPreviewTests-Runner` 与 `DTServiceHub` 各增至约 21 GB 的情况。以上现象与采集数据在方法内累积相符，但尚未经内存数据证实。

Simulator job 在测试期间每 20 秒记录一次可用内存、swap 和占用最多的进程（`test/native/scan-preview/sample-memory.sh`）。记录写入 artifact 中的 `scan-memory.log`，各进程的峰值打印在该步骤日志末尾。测试失败时仍会导出截图。

本地可用 XcodeGen 生成 `test/native/scan-preview/project.yml`，然后对 `ScanPreview` scheme 执行无签名 `xcodebuild test`（指定可用 iOS Simulator，关闭并行测试）。未配置 `PRISM_PREVIEW_LINK` 等环境变量时，三个 live 测试会跳过；fixture 测试通过不等于真实后端充值流程通过。

2026-11-29 在 Intel Mac、Xcode 26.3、iPhone 17 / iOS 26.3 上验证：完整 `ScanPreview` suite 为 14 项，3 项 live 测试按配置跳过，0 失败，`TEST SUCCEEDED`；用例执行约 16 分钟，测试会话约 21 分钟。此结果验证本地 fixture 回归，不代表 Xcode 27.1 CI 已重跑通过。
