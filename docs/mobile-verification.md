# 星轨移动端验收

## 当前证据

版本 0.1.0+1。iOS 验收提交 `e2880a55d67415c1317abc7aff4e4c956f2ba763` 与合入后的 main `5ae9484982a67c1c7d3ae03a2ef0634b571eebb2` 同树。以下是该候选的记录，后续构建应重新核验。

- Apple Silicon、Flutter 3.41.4、Dart 3.11.1、Xcode 27.3 (27C47)。本机分析与 24/24 项测试通过。基线 `8af05568` 同时完成格式、离线锁定依赖和源码预检。
- 基线 Debug 模拟器构建失败。Flutter.framework 包含 arm64 和 x86_64，两者均为 IOSSIMULATOR 且单独校验成功。Xcode 27.3 的 lipo 拒绝 Flutter 同次传入两个架构的 -verify_arch 调用。仅在 Debug.xcconfig 对 iphonesimulator SDK 使用 NATIVE_ARCH_ACTUAL 后，默认 Debug 构建通过，Runner、App 和 Flutter 均为 arm64 IOSSIMULATOR。未测 Intel 主机。
- 全新 iPhone 17 Pro 模拟器，iOS 27.3。空首页启动 30 秒同一 PID，未发现崩溃。经 Flutter 调试器调用应用控件回调，创建合成阅读轨道并记录 2/10 页、笔记和一颗星。simctl terminate 后重新启动，PID 变化，首页及专用容器中的记录一致。未通过原生触摸或键盘输入。已关闭专用模拟器。
- Android 通用 APK 已在 API 35 x86_64 模拟器上通过冷启动与断网恢复验收，详见[运行记录](#android-通用包运行验收)。
- **未验证** ARM64 单架构 APK 运行、Android 和 iOS 真机、iOS 断网恢复及系统剪贴板。备份、搜索、星钟与跨日等完整流程主要由组件测试覆盖。

- 两端名称「星轨」，应用标识 `dev.roadwhite.startrail`。iOS Runner 的三个配置均为此标识，测试目标另有 .RunnerTests 后缀。最低 iOS 15。单场景 Main → FlutterSceneDelegate，AppDelegate 通过隐式引擎注册插件。源码 Info.plist 无 UsageDescription 权限请求。自动签名配置不代表已有团队或分发凭证。
- AppIcon 19 个引用对应 15 张 PNG，含 1024 商店图。Android 五档为 48、72、96、144、192 像素。当前均为不透明 RGB。Android 主清单禁止应用备份，无显式权限，debug 和 profile 各声明 INTERNET 供开发工具使用。本次 Android Release 合并清单的结果见下文。
- **仅供测试，不可用于正式商店发布**。Android release 当前也使用 debug 签名。iOS 模拟器 .app 不能作为设备 IPA。不得为验收配置发布密钥、上传或更改系统权限。

## iPhoneOS 安装候选

基于 `26a6ae3d40d928d37812c55050c119e9e2d6875f`，Flutter 3.41.4 与 Xcode 27.3。锁定依赖、格式、静态分析、移动预检和 24 项测试通过。独立 iPhone 17 Pro 模拟器（iOS 27.3）上另行安装 Debug 版，冷启动 30 秒后进程一致，截图确认空首页，随后关闭设备。此项没有在真机运行 IPA。

设备候选 `Startrail-0.1.0-1-clean-unsigned.ipa` 共 6,808,135 字节，SHA-256 为 `e33c13012a8120a611d83c5080ecdab2bcf4e9eb62a8e1803c604b24c9ced12a`。ZIP CRC 通过，逐项检查文件名、原生库、签名与 plist，未检出个人主目录、原工作区标识或签名私钥。构建路径为隔离的中性目录。

使用中性目录执行 `flutter build ios --release --no-codesign --no-pub`，将 Runner.app 放入 Payload 后封装为 IPA。发布前逐项核验以下条件，签名前以同一预发布的 checksums.txt 为准。

1. 签名前核对 SHA-256 和 ZIP CRC。确认仅有一个 Payload/Runner.app，标识 dev.roadwhite.startrail，版本 0.1.0，构建号 1，最低 iOS 15.0。Runner、App、Flutter 与 path_provider_foundation 均为 arm64 IOS。
2. Runner 与 path_provider_foundation 未签名。App 和 Flutter 框架带可验证的 ad-hoc 签名，未设置 TeamIdentifier。包内无嵌入的描述文件。没有正式分发签名。
3. 仅从本仓库对应版本的预发布页获取通过检查的候选。在兼容设备上可尝试通过 AltStore 的 My Apps 添加本地 IPA，或使用合法的开发签名与描述文件对应用和嵌套代码重新签名。不要把凭据、证书或描述文件交给陌生签名服务。是否能安装、启动和续签取决于账户、设备与系统限制，尚无真机结论。

## 安全同步与预检

在 Mac 的项目根目录中先执行以下只读检查。确认远端属于 Road-White/startrail，避免将含凭据的 URL 写入日志。

```sh
git status --short --branch
git branch --show-current
git rev-parse HEAD
git remote
```

只有工作区干净、当前分支为 main、确认 origin 正确时才执行。存在用户修改、本地独有提交或分叉时停止同步，保留现场。不要强制覆盖、清理或自动暂存。

```sh
git fetch origin main &&
git merge-base --is-ancestor HEAD origin/main &&
git merge --ff-only origin/main &&
git rev-parse HEAD
```

记录实际 SHA。下列命令逐条检查退出码，失败即停。缓存不足时记录缺失项，不自动安装工具链。预检使用 Python 3 标准库及 Git，检查当前工作树中的已跟踪路径、常见签名文件名和 5 MiB 大文件，PNG 只检查头部与透明度声明。不扫描完整历史、所有秘密或二进制签名。

```sh
python3 tool/mobile_preflight.py
flutter --version
flutter --no-version-check pub get --offline --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter --no-version-check analyze --no-pub
flutter --no-version-check test --no-pub -r expanded
```

## iOS 专用模拟器

在 Mac 核对已有 Xcode 27.3、iOS 27.3 runtime 和 Flutter 3.41.4。只使用本次新建的设备，禁止用 booted 代替 UDID。以下为待执行步骤。确认列表包含所列标识后在同一终端运行，任何一步失败都不要继续安装。

```sh
xcodebuild -version
xcrun simctl list runtimes
xcrun simctl list devicetypes
uname -m
flutter build ios --simulator --debug --no-pub
app=build/ios/iphonesimulator/Runner.app
plutil -p "$app/Info.plist"
lipo -archs "$app/Runner"
lipo -archs "$app/Frameworks/Flutter.framework/Flutter"
```

核对标识、名称、版本号、构建号、场景和新增权限用途。遇到 arm64 / x86_64 双架构识别异常，先保存原始报错，检查终端是否经 Rosetta、Runner 和各 framework 是否包含模拟器所需切片。用 `xcrun vtool -show-build "$app/Runner"` 确认平台为 IOSSIMULATOR。区分 Flutter 识别报错、缺失切片和安装失败。不要盲目排除架构、裁剪二进制或更改全局设置。

```sh
udid=$(xcrun simctl create "Startrail-QA-$(date +%s)" com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro com.apple.CoreSimulator.SimRuntime.iOS-27-3)
echo "$udid"
xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" -b
open -a Simulator --args -CurrentDeviceUDID "$udid"
xcrun simctl spawn "$udid" uname -m
bundle=dev.roadwhite.startrail
xcrun simctl install "$udid" "$app"
xcrun simctl launch "$udid" "$bundle"
xcrun simctl spawn "$udid" launchctl list | grep -F "$bundle"
sleep 30
xcrun simctl spawn "$udid" launchctl list | grep -F "$bundle"
xcrun simctl spawn "$udid" log show --last 2m --style compact --predicate 'process == "Runner" OR eventMessage CONTAINS "dev.roadwhite.startrail"'
```

记录启动 PID，核实 30 秒前后同一应用 PID 存活、界面可交互，检查崩溃、未捕获异常和黑屏。无日志或找不到 PID 时标记未确认。下面的业务验收中用 `xcrun simctl terminate "$udid" "$bundle"` 后再次 launch，不能卸载或清数据。结束后只执行 `xcrun simctl shutdown "$udid"`，不关闭其他设备或 Simulator 应用。

## Android 测试候选

源码 `26a6ae3d40d928d37812c55050c119e9e2d6875f`。在独立 Linux x86_64 云环境中以 Flutter 3.41.4、Dart 3.11.1、Temurin JDK 17.0.21.1、Gradle 8.14 和 AGP 8.11.1 构建。使用官方 Android 命令行工具 19.0、SDK Platform 36（依赖另需 34）、Build Tools 35.0.0、Platform Tools 37.0.3、NDK 28.2.13676358 和 CMake 3.22.1。锁定依赖、格式、分析、移动预检及 24/24 项测试通过。未调用付费 CI。

| APK | ABI | 字节 | SHA-256 |
| --- | --- | ---: | --- |
| 通用 | arm64-v8a、armeabi-v7a、x86_64 | 48,209,401 | `fdd5ccea90b847f7a5bf2b9fd7f462540bf50b24f51ea51d742ee1a5544f859a` |
| 仅 ARM64 | arm64-v8a | 16,750,207 | `227ae12f55f00bd7d77b71f14ccb5b92f8703d210db6c32d8103692578c7eba9` |

两包的应用标识均为 `dev.roadwhite.startrail`，versionName 0.1.0、versionCode 1、minSdk 24、targetSdk 和 compileSdk 36。实际清单仅申请应用自定义签名级权限 `dev.roadwhite.startrail.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`，无 INTERNET。ZIP CRC、4 字节对齐、APK v2 签名均通过。两包使用同一临时 Android Debug 证书，证书 SHA-256 为 `d91b6b7073706460174f3c1fe4a523748beb9d5d7c6e84868fbc0bc97fb1694c`。

两包在中性路径重新构建，检查了 ZIP 条目、原生库和合并清单，未检出原工作区标识或个人主目录。测试签名已更换，不能直接覆盖安装旧测试包。新环境生成的测试密钥或将来的正式密钥可能不同，无法保证覆盖安装。遇到签名冲突时先导出并核实完整备份，切勿直接卸载或清除数据。最初的云构建环境没有 KVM，运行验收随后在独立的 GitHub 托管模拟器上完成。

在已获许可的隔离环境设置 JAVA_HOME 和 ANDROID_HOME，使用上文的预检流程。以下为两种独立构建方式，每次先保存并检查产物，再开始下一次构建，以免覆盖相同输出路径。单架构通过 Flutter 的目标平台参数生成，保留原 versionCode。重建后重新核对哈希与签名。

```sh
flutter pub get --enforce-lockfile
flutter build apk --release --no-pub
cp -n build/app/outputs/flutter-apk/app-release.apk ../startrail-universal.apk
flutter build apk --release --target-platform android-arm64 --no-pub
cp -n build/app/outputs/flutter-apk/app-release.apk ../startrail-arm64.apk
bt="$ANDROID_HOME/build-tools/35.0.0"
for apk in ../startrail-universal.apk ../startrail-arm64.apk; do
  unzip -tq "$apk"
  "$bt/aapt" dump badging "$apk"
  "$bt/aapt" dump permissions "$apk"
  "$bt/apksigner" verify --verbose --print-certs "$apk"
  "$bt/zipalign" -c 4 "$apk"
  sha256sum "$apk"
done
```

## Android 通用包运行验收

[GitHub Actions 运行 #53216605368](https://github.com/Road-White/startrail/actions/runs/53216605368) 直接安装了 [v0.1.0 预发布](https://github.com/Road-White/startrail/releases/tag/v0.1.0) 的通用 APK。下载后核对了上表通用包的 SHA-256、签名证书、清单和 ABI。仅运行了 x86_64 版本。

1. 在启用 KVM 的 Android API 35 x86_64 全新 AVD 上冷启动，前台进程 PID 2182 连续保持至少 30 秒。
2. 通过界面创建合成阅读轨道 `OrbitQA`，目标 10 页，推进 2 页并写入笔记 `FIFOqueue`。
3. 强制停止应用，在模拟器中打开飞行模式、关闭 Wi-Fi，确认没有默认网络。冷启动后 PID 为 2847，首页恢复 2/10 页和一次推进，足迹显示新增 2 页及原笔记。

[独立验收工作流](../.github/workflows/android-runtime.yml) 使用公开仓库免费的标准 `ubuntu-24.04` 托管运行器。仅限同仓库 `dot/android-runtime-v010` 分支向 `main` 提交且涉及该工作流或验收脚本的指定 PR 事件。原有 [手动检查](../.github/workflows/checks.yml) 仍仅手动触发。

## Android 专用模拟器

仅在已授权并装有 Android SDK 的环境，使用全新、无个人数据的测试 AVD。若缺 Gradle 或 SDK 缓存，记录阻塞。先用 `adb devices -l` 选择本次创建的 emulator 序列号，将其设为当前终端的 SERIAL。核对以下结果为 1 和预期 AVD 名称，拒绝真机和已有同包安装。

```sh
adb -s "$SERIAL" shell getprop ro.kernel.qemu
adb -s "$SERIAL" emu avd name
adb -s "$SERIAL" shell pm list packages dev.roadwhite.startrail
flutter build apk --debug --no-pub
apk=build/app/outputs/flutter-apk/app-debug.apk
apkanalyzer manifest print "$apk"
apksigner verify --print-certs "$apk"
adb -s "$SERIAL" install "$apk"
pkg=dev.roadwhite.startrail
adb -s "$SERIAL" shell am start -W -n "$pkg/.MainActivity"
adb -s "$SERIAL" shell pidof "$pkg"
sleep 30
adb -s "$SERIAL" shell pidof "$pkg"
adb -s "$SERIAL" shell dumpsys window | grep mCurrentFocus
adb -s "$SERIAL" logcat -d -b main -b system -b crash -t 2000
```

核对包名、版本、图标、标签、签名及权限。若另有测试 release APK，单独核查其合并清单是否引入 INTERNET。两次 PID 必须一致，焦点应为星轨，检查 ANR、崩溃和异常。重开使用 `adb -s "$SERIAL" shell am force-stop "$pkg"` 后重复启动命令。仅关闭本次专用 AVD。

## 两端业务检查

只用合成内容。确认模拟器与个人剪贴板隔离，无法隔离时跳过复制并记录。证据保存在仓库外，附 SHA、工具版本、设备、时间、截图、退出码和脱敏日志。每项标记通过、失败或未执行。

1. 首次启动为空。在「今日」创建阅读轨道「读懂一个概念」，目标 10 页，推进 2 页，笔记「读完一小节并用自己的话记一句理解」。检查 2/10、今日一颗星、足迹一条。
2. 结束进程，仅在测试设备内断网并独立确认无法联网，再冷启检查轨道、进度、笔记。iOS 模拟器共享宿主网络，无法安全隔离时只测重启，断网标记未执行。不要改宿主 DNS、网络或系统时间。
3. 在「足迹」分别搜索名称和笔记，检查无结果、清除、七日总量不变。归档后仍可搜索，恢复后核对记录。检查窄屏和大字号布局。
4. 轨道菜单打开 Markdown 预览，取消不复制，明确复制后核对单轨道、UTC 和笔记。完整备份另走「轨道」顶部入口。非空时不得提供恢复操作。用第二台全新专用模拟器验证非法 JSON 拒绝、有效备份显示 1 条轨道和 1 次推进、取消仍为空、确认后重开一致。不要为测试清空原设备。
5. 启动 10 分钟星钟，记下截止时间，后台停留、终止并重开，核对剩余时间和到期提示，无自动推进。再试取消及放弃取消。
6. 在真实本地午夜前后分别检查前台停留和后台返回。核对日期、今日星数、推荐顺序、七日窗口、搜索词与滚动位置。无跨日条件时注明仅有组件测试。最后撤回合成推进并确认星数和搜索结果更新。
