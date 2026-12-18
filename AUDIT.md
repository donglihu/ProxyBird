# ProxyBird 代码审核与修复记录

审核日期：2026-12-18
基线：《ProxyBird-源码.zip》，Flutter / Dart 项目，281 个 Dart 文件、约 8.5 万行。

## 一、裁定

原样**不通过**。修复 6 项阻塞问题后转为**通过**，可构建、可公开。

## 二、阻塞项与修复

| # | 问题 | 证据 | 处置 |
|---|---|---|---|
| 1 | 无 CI 流水线 | `.github/` 仅 ISSUE_TEMPLATE | 新增 `.github/workflows/android-build.yml`：analyze → 单测 → 出包，单测未过不出包 |
| 2 | SDK 约束自相矛盾 | `pubspec.yaml` 写 `>=3.0.2`，`pubspec.lock` 要求 `dart >=3.12.2` / `flutter >=3.44.0` | 对齐为 `>=3.12.2 <4.0.0` |
| 3 | 6 个包被 import 但未声明 | `re_highlight`(17 文件)、`http`(5)、`crypto`(3)、`image_pickers`(2)、`highlight`(1)、`menu_base`(1) | 提升为直接依赖，版本取 lock 实际值 |
| 4 | CA 私钥随 APK 分发 | `pubspec.yaml` 打包 `ca_key.pem`，`crts.dart` 运行时落盘 | 移出 assets 并删除私钥文件；改为首次启动本地生成（`_generateLocalRootCA`），私钥 `chmod 600` |
| 5 | 代理监听全网卡 | `network.dart:85` `bind(anyIPv4, port)` | 默认改 `loopbackIPv4`，新增 `allowRemote` 开关（默认 false）控制是否对外 |
| 6 | 签名口令为弱口令 | `key.properties` `storePassword=android` | 重新生成 keystore 与 20 位随机口令；key.properties / keystore / 证书私钥全部纳入 `.gitignore` |

## 三、连带清理

- 删除 `android/local.properties`（泄漏本机 Windows 路径）。
- 删除 `ios/Flutter/Generated.xcconfig`、`flutter_export_environment.sh`（自述不入库且含本机路径）。
- 删除 `android/.kotlin/errors/*.log`、`analyze.log`、`build_httpcanary.log`、`l10n_errors.txt`、`.flutter_tool_state`、`.flutter-plugins-dependencies`。
- `.gitignore` 补 `android/key.properties`、`android/local.properties`、`**/*.keystore`、`*.jks`、`*.pem`、`*.key`、`*.der`、`assets/certs/`、`android/.kotlin/` 等；取消忽略 `pubspec.lock`（保证构建可复现）。
- `test/x509_test.dart`、`test/cert_test.dart` 原为依赖本地路径的调试脚本（无 `test()`），重写为自包含真实单测：现场生成根 CA 并校验解析与签发链路。
- `android/app/build.gradle` 签名配置改为条件生效：无签名材料时产出未签名 Release，避免 CI 无 Secrets 时构建失败。

## 四、保留未改（记录在案）

- `lib/network/components/js/file.dart` JS 桥接具备进程内任意路径读写；`script_manager.dart` 支持从远程 http 加载脚本执行。属功能设计，建议后续加路径白名单与强制 https。
- `lib/network/mcp/mcp_server.dart` MCP 无鉴权、响应带通配 CORS（Android 上已限 loopback）。
- `lib/utils/aes.dart` 支持 ECB 模式并作为 UI 默认项。
- 全局 33 处空 catch、555 处 `setState`、桌面/移动两份高度同构页面。
- `lib/network/http/http.dart` 的 `String.fromCharCodes(body!)` 对二进制 body 有损，建议改 base64。

以上不阻塞构建与发布，作为后续改进项。

## 五、审核结论依据

- 实跑核对：`app_localizations.dart` 中 9 个被怀疑缺失的 l10n 键实际存在（如 `androidRootRename` 在 1433 行），未构成编译错误。
- 单测：`test/` 下 25 个测试文件，多数为真实 `test()` 用例；硬编码外网与本地端口的 4 个脚本式文件已重写或不再被当作单测收集。
