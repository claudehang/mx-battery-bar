import Foundation

public final class BatteryManager {
    private let bleReader = BLEBatteryReader()
    private var bleReadings: [DeviceBattery] = []
    private var ioReadings: [DeviceBattery] = []
    private var refreshTimer: Timer?

    public private(set) var devices: [DeviceBattery] = []
    public private(set) var bluetoothState: BluetoothAccessState = .unknown

    public var onUpdate: (([DeviceBattery], BluetoothAccessState) -> Void)?

    public init() {
        bleReader.onReadingsChanged = { [weak self] readings in
            guard let self else { return }
            self.bleReadings = readings
            self.recomputeAndNotify()
        }
        bleReader.onBluetoothStateChanged = { [weak self] state in
            guard let self else { return }
            self.bluetoothState = state
            self.recomputeAndNotify()
        }
    }

    public func start(interval: TimeInterval = 180) {
        refresh()
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
    }

    public func stop() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    public func refresh() {
        let snapshot = IORegistryBatteryReader.readSnapshot()
        ioReadings = snapshot.batteries
        bleReader.updateHIDUsageHints(snapshot.hidUsageHints)
        bleReader.refresh()
        recomputeAndNotify()
    }

    private func recomputeAndNotify() {
        devices = BatteryMerger.merge(bleReadings + ioReadings)
        onUpdate?(devices, bluetoothState)
    }
}
