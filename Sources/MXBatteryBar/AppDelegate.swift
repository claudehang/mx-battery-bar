import AppKit
import Foundation
import MXBatteryCore
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate {
    private enum PrefKey {
        static let lowBatteryAlertEnabled = "lowBatteryAlertEnabled"
        static let alwaysColorize = "alwaysColorize"
        static let iconStyle = "iconStyle"
    }

    private let lowBatteryThreshold = 20
    private let criticalBatteryThreshold = 10

    private let manager = BatteryManager()
    private let renderer = StatusBarRenderer()
    private var statusItem: NSStatusItem!
    private var notifiedLowDeviceIDs: Set<String> = []
    private var lastDevices: [DeviceBattery] = []
    private var lastBluetoothState: BluetoothAccessState = .unknown

    private var lowBatteryAlertEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: PrefKey.lowBatteryAlertEnabled) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: PrefKey.lowBatteryAlertEnabled)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: PrefKey.lowBatteryAlertEnabled)
        }
    }

    private var alwaysColorize: Bool {
        get { UserDefaults.standard.bool(forKey: PrefKey.alwaysColorize) }
        set { UserDefaults.standard.set(newValue, forKey: PrefKey.alwaysColorize) }
    }

    private var iconStyle: IconStyle {
        get {
            guard let raw = UserDefaults.standard.string(forKey: PrefKey.iconStyle),
                  let style = IconStyle(rawValue: raw) else {
                return .filled
            }
            return style
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: PrefKey.iconStyle)
        }
    }

    private var isBundledApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.imagePosition = .imageLeading

        if isBundledApp {
            requestNotificationAuthorizationIfNeeded()
        }

        manager.onUpdate = { [weak self] devices, btState in
            self?.handleUpdate(devices: devices, bluetoothState: btState)
        }
        manager.start(interval: 180)

        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(handleWake),
            name: NSWorkspace.didWakeNotification,
            object: nil
        )

        renderStatusBar(devices: [], bluetoothState: .unknown)
        rebuildMenu()
    }

    func applicationWillTerminate(_ notification: Notification) {
        manager.stop()
    }

    @objc private func handleWake() {
        // Delay slightly so macOS Bluetooth stack finishes reconnecting peripherals.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            self?.manager.refresh()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 6.0) { [weak self] in
            self?.manager.refresh()
        }
    }

    private func handleUpdate(devices: [DeviceBattery], bluetoothState: BluetoothAccessState) {
        lastDevices = devices
        lastBluetoothState = bluetoothState
        renderStatusBar(devices: devices, bluetoothState: bluetoothState)
        rebuildMenu()
        checkLowBatteryNotifications(devices: devices)
    }

    // MARK: - Menu Bar Rendering

    private func renderStatusBar(devices: [DeviceBattery], bluetoothState: BluetoothAccessState) {
        guard let button = statusItem.button else { return }
        button.title = ""
        button.attributedTitle = NSAttributedString()
        button.imagePosition = .imageOnly

        if bluetoothState == .unauthorized {
            button.image = renderer.renderMessage(symbolName: "exclamationmark.triangle.fill", text: "需蓝牙权限", tint: .systemOrange)
            return
        }

        if bluetoothState == .poweredOff {
            button.image = renderer.renderMessage(symbolName: "bolt.slash.fill", text: "蓝牙已关", tint: nil)
            return
        }

        guard !devices.isEmpty else {
            button.image = renderer.renderMessage(symbolName: "battery.50percent", text: "--", tint: nil)
            return
        }

        let options = StatusBarRenderOptions(
            iconStyle: iconStyle,
            alwaysColorize: alwaysColorize,
            lowThreshold: lowBatteryThreshold,
            criticalThreshold: criticalBatteryThreshold
        )
        button.image = renderer.renderDevices(devices, options: options)
    }

    // MARK: - Dropdown Menu

    private func rebuildMenu() {
        let menu = NSMenu()
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm:ss"

        if lastBluetoothState == .unauthorized {
            let warn = NSMenuItem(title: "请在系统设置 → 隐私与安全性 → 蓝牙 中允许 MXBatteryBar", action: #selector(openBluetoothPrivacySettings), keyEquivalent: "")
            warn.target = self
            menu.addItem(warn)
            menu.addItem(.separator())
        } else if lastBluetoothState == .poweredOff {
            let offItem = NSMenuItem(title: "系统蓝牙当前已关闭", action: nil, keyEquivalent: "")
            offItem.isEnabled = false
            menu.addItem(offItem)
            menu.addItem(.separator())
        }

        if lastDevices.isEmpty {
            let emptyItem = NSMenuItem(title: "暂未读取到蓝牙键鼠电量（可点击下方刷新）", action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
        } else {
            for device in lastDevices {
                let chargeStr = (device.isCharging == true) ? "（充电中）" : ""
                let title = "\(device.name) — \(device.percentage)%\(chargeStr)"
                let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
                if let icon = NSImage(systemSymbolName: device.kind.sfSymbolName, accessibilityDescription: device.kind.localizedLabel) {
                    icon.isTemplate = true
                    item.image = icon
                }
                item.isEnabled = false
                menu.addItem(item)

                let subTitle = "    \(device.kind.localizedLabel) · \(device.source.rawValue) · 更新于 \(timeFormatter.string(from: device.updatedAt))"
                let subItem = NSMenuItem(title: subTitle, action: nil, keyEquivalent: "")
                subItem.isEnabled = false
                menu.addItem(subItem)
            }
        }

        menu.addItem(.separator())

        let refreshItem = NSMenuItem(title: "立即刷新", action: #selector(refreshNow), keyEquivalent: "r")
        refreshItem.target = self
        menu.addItem(refreshItem)

        let iconStyleItem = NSMenuItem(title: "实心图标风格", action: #selector(toggleIconStyle), keyEquivalent: "")
        iconStyleItem.target = self
        iconStyleItem.state = (iconStyle == .filled) ? .on : .off
        menu.addItem(iconStyleItem)

        let colorItem = NSMenuItem(title: "始终按电量标色（绿/橙/红）", action: #selector(toggleAlwaysColorize), keyEquivalent: "")
        colorItem.target = self
        colorItem.state = alwaysColorize ? .on : .off
        menu.addItem(colorItem)

        let alertItem = NSMenuItem(title: "低电量通知（≤ \(lowBatteryThreshold)%）", action: #selector(toggleLowBatteryAlert), keyEquivalent: "")
        alertItem.target = self
        alertItem.state = lowBatteryAlertEnabled ? .on : .off
        menu.addItem(alertItem)

        let loginItem = NSMenuItem(title: "开机自动启动", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = LaunchAtLogin.isEnabled ? .on : .off
        menu.addItem(loginItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "退出 MXBatteryBar", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    @objc private func refreshNow() {
        manager.refresh()
    }

    @objc private func toggleIconStyle() {
        iconStyle = (iconStyle == .filled) ? .outline : .filled
        renderStatusBar(devices: lastDevices, bluetoothState: lastBluetoothState)
        rebuildMenu()
    }

    @objc private func toggleAlwaysColorize() {
        alwaysColorize.toggle()
        renderStatusBar(devices: lastDevices, bluetoothState: lastBluetoothState)
        rebuildMenu()
    }

    @objc private func toggleLowBatteryAlert() {
        lowBatteryAlertEnabled.toggle()
        if lowBatteryAlertEnabled && isBundledApp {
            requestNotificationAuthorizationIfNeeded()
        }
        rebuildMenu()
    }

    @objc private func toggleLaunchAtLogin() {
        LaunchAtLogin.setEnabled(!LaunchAtLogin.isEnabled)
        rebuildMenu()
    }

    @objc private func openBluetoothPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    // MARK: - Low Battery Notifications

    private func requestNotificationAuthorizationIfNeeded() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func checkLowBatteryNotifications(devices: [DeviceBattery]) {
        guard lowBatteryAlertEnabled, isBundledApp else { return }

        for device in devices {
            if device.percentage <= lowBatteryThreshold && device.isCharging != true {
                if !notifiedLowDeviceIDs.contains(device.id) {
                    notifiedLowDeviceIDs.insert(device.id)
                    postLowBatteryNotification(for: device)
                }
            } else if device.percentage > lowBatteryThreshold + 5 {
                notifiedLowDeviceIDs.remove(device.id)
            }
        }
    }

    private func postLowBatteryNotification(for device: DeviceBattery) {
        let content = UNMutableNotificationContent()
        content.title = "\(device.name) 电量偏低"
        content.body = "当前剩余电量 \(device.percentage)%，建议及时充电。"
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: "low-battery-\(device.id)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
