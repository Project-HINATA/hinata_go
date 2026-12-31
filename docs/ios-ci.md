# iOS 发布 CI

`.github/workflows/ios.yml` 使用 GitHub 托管的 `macos-26` runner，固定选择镜像内的 Xcode 26.5，并通过 `subosito/flutter-action` 安装 Flutter 3.47.2。工作流同时设置全局 `xcode-select` 和 `DEVELOPER_DIR`，因为 Flutter 原生资源构建可能不继承后者。Fastlane 使用 runner 镜像预装版本，Homebrew 路径由 `brew --prefix` 获取，不依赖自托管机器的工具或 `/usr/local/bin`。

所有 iOS 发布共用 `ios-publish` 并发组，正在进行的构建不会被新提交取消，避免同时计算并上传相同 App Store 构建号。单个 job 最长运行 60 分钟。

推送到 `main` 仍只上传 TestFlight。手动运行可选择 `beta` 或 `production`；后者沿用现有 App Store 审核与发布流程。主 App、App Clip 和两个 Live Activity 扩展的签名及版本校验保持原流程。

TestFlight 的版本为 `pubspec.yaml` 基础版本的补丁号加一，生产发布使用基础版本。基础版本现为 `2.7.1`，下一测试版为 `2.7.2`。App Store 审核通过后不能继续上传同版本测试包；如出现 `90186` / `90062`，应推进基础版本，再重新构建上传。再次发布生产版前也须先将基础版本提高到已获批版本之上。

签名沿用仓库 Secrets：`IOS_ASC_KEY_ID`、`IOS_ASC_ISSUER_ID`、`IOS_ASC_KEY_P8_BASE64`、`IOS_SIGNING_P12_BASE64`、`IOS_SIGNING_P12_PASSWORD`。证书导入临时 keychain，API 私钥仅写入临时文件，结束时清理。私有插件仍使用 `LOCAL_PLUGINS_*` 与 `CARDCIPHER_*` Secrets 拉取。无需自托管 runner 的登录凭据、已有 provisioning profile 或本地 Flutter 安装。

迁移前的失败运行已完成 archive，但在 exportArchive 写入 `.symbols` 文件时失败，并出现 Apple 接口 401；迁移后的导出及上传结果以新的 GitHub Actions 运行记录为准。

Runner 镜像参考：[GitHub macOS 26 软件清单](https://github.com/actions/runner-images/blob/main/images/macos/macos-26-arm64-Readme.md)。更新 Xcode 固定版本前，应确认它仍包含在该镜像中。

## PR 原生回归

`native-checks.yml` 在 pull_request 上执行 macOS Swift 原生检查和 Flutter 格式/静态分析。`native-simulator.yml` 执行无签名 iOS 模拟器首屏/选卡截图，只在 App Clip 的代码（`ios/PrismClip`、`ios/PrismCore`）或测试自身有改动时运行，也可以在 Actions 里手动运行；`scan-preview/project.yml` 增加这些路径以外的源文件时，要同时加进该工作流的 `paths`。两者都独立于 iOS 发布流程。扫码用例使用模拟 HTTP 与认证/定位边界，编译真实共享 Swift 模型、API 与 view model；不读取发布签名密钥，不上传 TestFlight。请求退避与接口配合见 [原生 PRiSM 接口文档](prism-web-integration.md#native-scan-performance-and-prism-request-budgets)。


### Simulator 通知回归

Simulator job 的预算为 45 分钟（包含启动、编译和串行 UI 测试），`xcodebuild` 输出通过 `tee` 实时写入日志，失败仍由 `pipefail` 传播。`testServerNotices` 对 `display: none` 的通知验证流程而不要求显示 body；卡片动作使用包含卡片的页面。Toast 位置通过唯一 `page-toast` 标识定位，避免容器与子文本同名导致 XCTest 多重匹配。

`testServerNotices` 默认只跑 20 个代表场景（原清单 92 个）：覆盖登录、绑定、入场、会话失效、设备不可用、定位授权、表单校验、兑换、计费计划、刷卡成功/失败、未知结果、toast、读卡等待/成功/离开取消，以及卡片加载/失败。其他测试继续覆盖页面状态、通知分类、投币冷却、双语余额不足、sheet 和滑动交互；相同呈现方式的其他文案不再逐项截图。全量清单保留，显式设置 `TEST_RUNNER_PRISM_NOTICE_CODES=all` 可跑全量，逗号分隔代码可跑指定子集（传入 runner 后为 `PRISM_NOTICE_CODES`）；未知代码使测试失败。开始时启动一次 App，之后切换通知时不再重启：测试把下一个通知在清单中的序号写入 Darwin 通知 `moe.neri.hinatago.scanpreview.next-audit` 的 state 并发出通知（测试进程和 App 在同一个模拟器里）；预览宿主收到后换上全新的 view model 和视图树，上一个通知的弹窗、键盘和提示随之消失。宿主在不可见的 `preview-audit` 元素上标出当前通知，测试等它变成新代码后再继续。注意不能用 `XCUIApplication.open(_:)`：它会先重启 App 再打开 URL。读卡类通知（`action: capture`）会在后台轮询，还会退到主屏幕，所以它和紧随其后的那一个通知仍各自重新启动。

这样做是为了减少 App 的启动和终止次数。CI 上每次启动要花 5–8 秒建立自动化会话并等待 idle，约 90 个通知逐个重启要 15–23 分钟。更重要的是，失败都发生在终止或启动 App 这一步。2026-11-29 起 CI 多次报 `Failed to terminate` 或 `does not have a process ID`，失败的通知每次不同。PR #37 在 CI 上记录了测试期间的进程情况：模拟器启动后不固定的某个时刻，会集中拉起 `BackgroundShortcutRunner`、`healthappd`、地图与健康 Widget 等后台进程，这段时间 XCTest 的每一步都明显变慢；正好赶上终止 App 时，终止就会超时。整个过程中 runner 不超过约 400 MB、没有 swap，关闭 Xcode 自带屏幕采集的一组同样失败，因此排除了内存累积和自动截图。

不使用 `-retry-tests-on-failure`。试过之后发现，模拟器一旦关不掉 App，重试的那次也失败；之后下一个测试启动前终止旧 App 卡了 22 分钟，直到任务超时。

Simulator job 在测试期间每 20 秒记录一次可用内存、swap、占用内存最多和 CPU 最高的进程，以及预览 App 每个进程的累计 CPU 时间（`test/native/scan-preview/sample-load.sh`）。记录写入 artifact 中的 `scan-load.log`。步骤日志末尾会打印三项汇总：各进程的内存峰值、App 在相邻两次采样之间的实际 CPU 占用，以及前十个进程合计超过两个核的采样点。测试失败时仍会导出截图。

本地可用 XcodeGen 生成 `test/native/scan-preview/project.yml`，然后对 `ScanPreview` scheme 执行无签名 `xcodebuild test`（指定可用 iOS Simulator，关闭并行测试）。未配置 `PRISM_PREVIEW_LINK` 等环境变量时，三个 live 测试会跳过；fixture 测试通过不等于真实后端充值流程通过。

2026-11-29 在 Intel Mac、Xcode 26.3、iPhone 17 / iOS 26.3 上验证：完整 `ScanPreview` suite 为 14 项，3 项 live 测试按配置跳过，0 失败，`TEST SUCCEEDED`；用例执行约 16 分钟，测试会话约 21 分钟。此结果验证本地 fixture 回归，不代表 Xcode 27.1 CI 已重跑通过。

`testToastSwipeDismissal` 在同一次启动内依次重新触发 toast，验证左、右、上滑消失，最后验证下滑保留，避免四次相同启动。通知分类测试不再重复检查余额不足弹窗；中文和英文结账测试仍验证弹窗文案、关闭后可重试，sheet 测试仍验证账单弹窗。合计减少 4 次 App 启动。
