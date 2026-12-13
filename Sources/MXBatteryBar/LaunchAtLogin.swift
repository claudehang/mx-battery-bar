import Foundation

enum LaunchAtLogin {
    private static let label = "com.local.MXBatteryBar"

    private static var plistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(label).plist")
    }

    static var isEnabled: Bool {
        FileManager.default.fileExists(atPath: plistURL.path)
    }

    @discardableResult
    static func setEnabled(_ enabled: Bool) -> Bool {
        let fm = FileManager.default
        if !enabled {
            try? fm.removeItem(at: plistURL)
            return true
        }

        let execPath = resolvedExecutablePath()
        let plist: [String: Any] = [
            "Label": label,
            "ProgramArguments": [execPath],
            "RunAtLoad": true,
            "KeepAlive": false,
            "ProcessType": "Interactive"
        ]

        do {
            try fm.createDirectory(at: plistURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try data.write(to: plistURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    private static func resolvedExecutablePath() -> String {
        let appsBinary = "/Applications/MXBatteryBar.app/Contents/MacOS/MXBatteryBar"
        if FileManager.default.isExecutableFile(atPath: appsBinary) {
            return appsBinary
        }
        return Bundle.main.executablePath ?? ProcessInfo.processInfo.arguments[0]
    }
}
