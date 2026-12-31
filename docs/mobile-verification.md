# 星轨移动端验收

## 当前证据

基线 `47e384e2efdfb48ba694e165d785ed5eb65ec250`，版本 0.1.0+1。Linux 使用 Flutter 3.41.4、Dart 3.11.1，离线锁定依赖、格式、分析通过，24/24 项单元和组件测试通过。包括临时文件重开、写入失败、模拟生命周期和时钟。剪贴板使用模拟通道。组件渲染、源码检查均不能证明设备构建或安装成功。

- **尚待验证**：当前提交的 iOS 模拟器包、Android APK、真机、系统剪贴板、真实断网和进程重启。云环境缺少 Xcode、Android SDK、adb 和 KVM。私库工作流仅手动触发，本次未运行，免费额度未核验。
- 两端名称「星轨」，应用标识 `dev.roadwhite.startrail`。iOS Runner 的三个配置均为此标识，测试目标另有 .RunnerTests 后缀。最低 iOS 15。单场景 Main → FlutterSceneDelegate，AppDelegate 通过隐式引擎注册插件。源码 Info.plist 无 UsageDescription 权限请求。自动签名配置不代表已有团队或分发凭证。
- AppIcon 19 个引用对应 15 张 PNG，含 1024 商店图。Android 五档为 48、72、96、144、192 像素。当前均为不透明 RGB。Android 主清单禁止应用备份，无显式权限，debug 和 profile 各声明 INTERNET 供开发工具使用。仍须复查最终合并清单及打包后的 Info.plist。
- **禁止直接分发**。Android release 当前也使用 debug 签名。iOS 模拟器 .app 不能作为设备 IPA。不得为验收配置发布密钥、上传或更改系统权限。

## 安全同步与预检

在 Mac 的原项目中先执行以下只读检查。确认远端属于 Road-White/startrail，避免将含凭据的 URL 写入日志。

```sh
cd ~/tool/startrail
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
