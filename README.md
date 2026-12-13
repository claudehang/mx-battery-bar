# MXBatteryBar

极简原生 macOS Swift 菜单栏电量工具，用于在顶部菜单栏常驻显示蓝牙键盘和鼠标（如 **Logitech MX KEYS S**、**MX Master 4** 等 BLE 外设及 Apple 键鼠）的实时电量。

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
│   └── generate_icon.swift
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

# 命令行探针检测当前可读取到的电量
make probe
```

## 权限说明

首次启动 `MXBatteryBar.app` 时，macOS 会弹出蓝牙权限申请，点击允许即可（也可在 **系统设置 → 隐私与安全性 → 蓝牙** 中手动勾选 `MXBatteryBar`）。无需开启输入监控或辅助功能权限。
