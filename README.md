# 星轨 · Startrail

把一本书、一个项目或一段日常变成一条轨道。每次推进，记录实际进度和一句发现，点亮一颗星。

在「今日」选择探索方向，设置名称与目标数量。在「轨道」中筛选、编辑、归档或撤回上一次推进。在「足迹」回看笔记和最近七天的每日推进次数。按设备本地日期统计，阅读页数、项目步数和日常次数分别汇总。归档保留足迹，撤回会同步更新。可在本地按轨道名或笔记搜索全部历史，清除关键词即可恢复列表。搜索不会改变七日概览。达到目标会自动完成。

Startrail is a private, offline Flutter journal for reading, projects and everyday adventures. Each step lights a star. The interface is in Chinese.

[移动端验收指南](docs/mobile-verification.md) · 在仓库根目录执行 `python3 tool/mobile_preflight.py` 检查平台配置与图标。

## 数据与运行

无需登录。记录保存在应用本地目录的 JSON 文件中，没有内置云同步或独立加密。卸载应用可能清除记录。

Version 0.1.0+1 · Flutter 3.41.4 · Dart 3.11.1 · iOS and Android project targets

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

已在 Apple Silicon 上的 iOS 27.3 模拟器验证首次启动、合成阅读记录和终止进程后的恢复。iPhoneOS 版为未签名候选，需用 AltStore 或其他合法方式签名后再尝试安装。

Android 已构建通用和 arm64-v8a 两种测试签名 APK，最低 Android 7.0，均未申请联网权限。已在 [Android API 35 x86_64 KVM 模拟器](https://github.com/Road-White/startrail/actions/runs/53216605368) 上验证 v0.1.0 通用包冷启动和断网重启后的阅读进度、笔记恢复。ARM64 单架构包运行、两端真机、系统剪贴板和 Intel Mac 尚未验证。

本次 Android 测试证书已更换，旧测试包用户请先导出并核验完整备份，切勿直接卸载。详见[验收记录](docs/mobile-verification.md#当前证据)。

The iOS simulator smoke test passed. The device IPA requires signing. Android test-signed release APKs passed static checks. The [universal APK](https://github.com/Road-White/startrail/actions/runs/53216605368) restored progress and notes after an offline cold start on an Android 35 x86_64 emulator. The ARM64-only APK, physical devices and system clipboard remain untested.

## 手动备份与恢复

在「轨道」页点击顶部回转箭头进入「备份与恢复」。有记录时，「复制完整备份」把全部轨道（含归档）与笔记复制到系统剪贴板。请立即粘贴并另存为可信位置的 UTF-8 纯文本，核对保存结果。剪贴板可能跨设备同步或被覆盖，卸载可能清空本地数据。星轨不会自动读取剪贴板或上传备份。

空白档案可手动粘贴原始 JSON，检查轨道数和推进次数，再确认恢复。不合并、不覆盖。仅接受星轨原样输出的版本 1 紧凑格式（最多 512 KiB），请勿重新排版或调整字段顺序。超限拒绝整份操作。单轨道菜单中的 Markdown 仅供阅读，不能用于恢复。

## 专注星钟

在「今日」星图左上角选择 10、25 或 45 分钟。一次只运行一个星钟，可确认取消。截止时间单独保存在本机，不随轨道备份导出。返回应用或重新启动后按原截止时间计算，系统时间调整可能影响显示。仅在星钟页面和「今日」入口提示到期，无后台通知。结束后可自行选择轨道手动推进，计时不会生成记录。
