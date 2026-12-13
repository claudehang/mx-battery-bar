@preconcurrency import CoreBluetooth
import Foundation

public final class BLEBatteryReader: NSObject, @unchecked Sendable {
    private static let batteryServiceUUID = CBUUID(string: "180F")
    private static let hidServiceUUID = CBUUID(string: "1812")
    private static let batteryLevelCharUUID = CBUUID(string: "2A19")
    private static let batteryPowerStateCharUUID = CBUUID(string: "2A1A")

    private let bleQueue = DispatchQueue(label: "com.local.MXBatteryBar.ble", qos: .utility)
    private var centralManager: CBCentralManager!
    private var retainedPeripherals: [UUID: CBPeripheral] = [:]
    private var batteryLevels: [UUID: Int] = [:]
    private var chargingStates: [UUID: Bool] = [:]
    private var lastUpdated: [UUID: Date] = [:]
    private var hidUsageHints: [String: Int] = [:]

    public var onReadingsChanged: (([DeviceBattery]) -> Void)?
    public var onBluetoothStateChanged: ((BluetoothAccessState) -> Void)?

    public private(set) var accessState: BluetoothAccessState = .unknown

    public override init() {
        super.init()
        self.centralManager = CBCentralManager(delegate: self, queue: bleQueue)
    }

    public func updateHIDUsageHints(_ hints: [String: Int]) {
        bleQueue.async { [weak self] in
            guard let self else { return }
            self.hidUsageHints = hints
            self.emitReadingsOnBLEQueue()
        }
    }

    public func refresh() {
        bleQueue.async { [weak self] in
            self?.refreshOnBLEQueue()
        }
    }

    private func refreshOnBLEQueue() {
        guard centralManager.state == .poweredOn else { return }

        // Retrieve all BLE peripherals already connected at the macOS system level
        // exposing Battery Service (0x180F) or HID over GATT (0x1812).
        let withBattery = centralManager.retrieveConnectedPeripherals(withServices: [Self.batteryServiceUUID])
        let withHID = centralManager.retrieveConnectedPeripherals(withServices: [Self.hidServiceUUID])

        var discoveredByID: [UUID: CBPeripheral] = [:]
        for p in withBattery + withHID {
            discoveredByID[p.identifier] = p
        }

        // Prune peripherals no longer connected at the OS level.
        let activeIDs = Set(discoveredByID.keys)
        for staleID in Array(retainedPeripherals.keys) where !activeIDs.contains(staleID) {
            if let stale = retainedPeripherals.removeValue(forKey: staleID) {
                centralManager.cancelPeripheralConnection(stale)
            }
            batteryLevels.removeValue(forKey: staleID)
            chargingStates.removeValue(forKey: staleID)
            lastUpdated.removeValue(forKey: staleID)
        }

        for (id, peripheral) in discoveredByID {
            retainedPeripherals[id] = peripheral
            peripheral.delegate = self

            switch peripheral.state {
            case .connected:
                readBatteryCharacteristics(for: peripheral)
            case .connecting:
                break
            default:
                centralManager.connect(peripheral, options: nil)
            }
        }

        emitReadingsOnBLEQueue()
    }

    private func snapshotReadingsOnBLEQueue() -> [DeviceBattery] {
        var result: [DeviceBattery] = []
        for (id, level) in batteryLevels {
            guard let peripheral = retainedPeripherals[id] else { continue }
            let name = (peripheral.name?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 } ?? "Bluetooth Device"
            let hint = hidUsageHints[name.lowercased()]
            let kind = DeviceKind.infer(fromName: name, hidPrimaryUsage: hint)
            result.append(
                DeviceBattery(
                    id: id.uuidString,
                    name: name,
                    kind: kind,
                    percentage: level,
                    isCharging: chargingStates[id],
                    source: .bleGATT,
                    updatedAt: lastUpdated[id] ?? Date()
                )
            )
        }
        return result
    }

    private func readBatteryCharacteristics(for peripheral: CBPeripheral) {
        if let batteryService = peripheral.services?.first(where: { $0.uuid == Self.batteryServiceUUID }),
           let chars = batteryService.characteristics, !chars.isEmpty {
            for char in chars where char.uuid == Self.batteryLevelCharUUID || char.uuid == Self.batteryPowerStateCharUUID {
                peripheral.readValue(for: char)
            }
        } else {
            peripheral.discoverServices([Self.batteryServiceUUID])
        }
    }

    private func emitReadingsOnBLEQueue() {
        let snapshot = snapshotReadingsOnBLEQueue()
        DispatchQueue.main.async { [weak self] in
            self?.onReadingsChanged?(snapshot)
        }
    }
}

extension BLEBatteryReader: CBCentralManagerDelegate {
    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let mapped: BluetoothAccessState
        switch central.state {
        case .poweredOn:
            mapped = .poweredOn
        case .poweredOff:
            mapped = .poweredOff
        case .unauthorized:
            mapped = .unauthorized
        case .unsupported:
            mapped = .unsupported
        default:
            mapped = .unknown
        }
        DispatchQueue.main.async { [weak self] in
            self?.accessState = mapped
            self?.onBluetoothStateChanged?(mapped)
        }

        if mapped == .poweredOn {
            refreshOnBLEQueue()
        } else {
            batteryLevels.removeAll()
            chargingStates.removeAll()
            emitReadingsOnBLEQueue()
        }
    }

    public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.delegate = self
        peripheral.discoverServices([Self.batteryServiceUUID])
    }

    public func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        let id = peripheral.identifier
        batteryLevels.removeValue(forKey: id)
        chargingStates.removeValue(forKey: id)
        lastUpdated.removeValue(forKey: id)
        retainedPeripherals.removeValue(forKey: id)
        emitReadingsOnBLEQueue()
    }

    public func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        retainedPeripherals.removeValue(forKey: peripheral.identifier)
    }
}

extension BLEBatteryReader: CBPeripheralDelegate {
    public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil, let services = peripheral.services else { return }
        for service in services where service.uuid == Self.batteryServiceUUID {
            peripheral.discoverCharacteristics(
                [Self.batteryLevelCharUUID, Self.batteryPowerStateCharUUID],
                for: service
            )
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard error == nil, let characteristics = service.characteristics else { return }
        for char in characteristics {
            if char.uuid == Self.batteryLevelCharUUID || char.uuid == Self.batteryPowerStateCharUUID {
                peripheral.readValue(for: char)
                if char.properties.contains(.notify) {
                    peripheral.setNotifyValue(true, for: char)
                }
            }
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, let data = characteristic.value, !data.isEmpty else { return }
        let id = peripheral.identifier

        if characteristic.uuid == Self.batteryLevelCharUUID {
            let level = Int(data[0])
            guard (0...100).contains(level) else { return }
            batteryLevels[id] = level
            lastUpdated[id] = Date()
            emitReadingsOnBLEQueue()
        } else if characteristic.uuid == Self.batteryPowerStateCharUUID {
            if let charging = BLEPowerStateParser.parseIsCharging(from: data) {
                chargingStates[id] = charging
                lastUpdated[id] = Date()
                emitReadingsOnBLEQueue()
            }
        }
    }
}
