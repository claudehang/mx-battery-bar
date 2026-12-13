# MXBatteryBar

极简原生 macOS Swift 菜单栏电量工具，用于在顶部菜单栏常驻显示蓝牙键盘和鼠标（如 **Logitech MX KEYS S**、**MX Master 4** 等 BLE 外设及 Apple 键鼠）的实时电量。

## 下载安装

前往 [Releases](https://github.com/claudehang/mx-battery-bar/releases/latest) 页面下载最新版安装包（Universal 二进制，同时支持 Apple Silicon 与 Intel Mac，需 macOS 14.0+）：

1. 下载 `MXBatteryBar-x.x.x-macOS.dmg`，双击打开后将 **MXBatteryBar.app** 拖入 **Applications（应用程序）** 文件夹。
2. 由于本开源项目采用本地自签名（未购买 Apple 开发者公证），首次打开若提示「无法验证开发者」或「已损坏」，在终端执行一次以下命令移除隔离属性后即可正常打开：
   ```bash
   xattr -dr com.apple.quarantine /Applications/MXBatteryBar.app
   ```
3. 首次启动时会弹出 macOS **蓝牙权限** 申请，点击 **允许** 即可在顶部菜单栏看到键盘和鼠标的实时电量。

## 特性

- 顶部菜单栏常驻显示图标与百分比（键盘在前、鼠标在后，支持像素级光学居中、实心/线框图标切换、等宽数字与深浅色自适应）
- 原生零第三方依赖，通过 **CoreBluetooth BLE GATT Battery Service (`0x180F` / `0x2A19`)** 实时读取与订阅设备电量，并保留 **IORegistry** 回退支持
- 硬件上报即时推送 + 每 3 分钟定时刷新 + 休眠唤醒自动刷新 + 手动刷新
- 支持低电量系统通知（≤ 20%）与低电量颜色提醒（≤ 20% 橙色，≤ 10% 红色）
- 支持通过 `~/Library/LaunchAgents` 一键切换开机自动启动
- 内置 macOS 风格应用图标生成脚本与全分辨率 `AppIcon.icns`

## 目录结构

```text
mx-battery-bar/
├── Package.swift
├── Makefile
├── Resources/
│   ├── Info.plist
│   └── AppIcon.icns
├── Scripts/
│   ├── generate_icon.swift
│   └── package_release.sh
├── Sources/
│   ├── MXBatteryCore/
│   │   ├── DeviceModels.swift
│   │   ├── IORegistryBatteryReader.swift
│   │   ├── BLEBatteryReader.swift
│   │   └── BatteryManager.swift
│   └── MXBatteryBar/
│       ├── main.swift
│       ├── AppDelegate.swift
│       ├── StatusBarRenderer.swift
│       └── LaunchAtLogin.swift
└── Tests/
    └── MXBatteryBarTests/
        └── DeviceModelsTests.swift
```

## 构建与运行

```bash
# 运行单元测试
make test

# 重新生成 macOS 应用图标 (Resources/AppIcon.icns)
make icon

# 构建 .app 包到 build/MXBatteryBar.app
make app

# 启动菜单栏应用
make run

# 安装到 /Applications/MXBatteryBar.app
make install

# 打包发布版 Universal DMG / ZIP 与 SHA256SUMS.txt 到 dist/
make dist

# 命令行探针检测当前可读取到的电量
make probe
```

## 权限说明

首次启动 `MXBatteryBar.app` 时，macOS 会弹出蓝牙权限申请，点击允许即可（也可在 **系统设置 → 隐私与安全性 → 蓝牙** 中手动勾选 `MXBatteryBar`）。无需开启输入监控或辅助功能权限。

## 许可证

本项目基于 [MIT License](./LICENSE) 开源。
