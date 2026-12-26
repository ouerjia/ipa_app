import Foundation
import CoreBluetooth

enum DeviceKind: String {
    case headphone, watch, keyboard, mouse, speaker, phone, printer
    case health, sensor, power, car, tag, unknown

    var label: String {
        switch self {
        case .headphone: return "耳机"
        case .watch: return "手表"
        case .keyboard: return "键盘"
        case .mouse: return "鼠标"
        case .speaker: return "音箱"
        case .phone: return "手机"
        case .printer: return "打印机"
        case .health: return "健康设备"
        case .sensor: return "传感器"
        case .power: return "电源"
        case .car: return "车载"
        case .tag: return "追踪器"
        case .unknown: return "蓝牙设备"
        }
    }

    var emoji: String {
        switch self {
        case .headphone: return "🎧"
        case .watch: return "⌚"
        case .keyboard: return "⌨️"
        case .mouse: return "🖱️"
        case .speaker: return "🔊"
        case .phone: return "📱"
        case .printer: return "🖨️"
        case .health: return "🩺"
        case .sensor: return "📡"
        case .power: return "🔋"
        case .car: return "🚗"
        case .tag: return "🏷️"
        case .unknown: return "❓"
        }
    }

    static func guess(_ name: String?) -> DeviceKind {
        guard let raw = name?.lowercased(), !raw.isEmpty else { return .unknown }
        let table: [(DeviceKind, [String])] = [
            (.headphone, ["airpods", "buds", "headphone", "耳机", "wh-", "wf-", "freebuds", "soundcore", "jbl", "beats"]),
            (.watch, ["watch", "手表", "band", "手环", "amazfit", "gtr", "gts"]),
            (.keyboard, ["keyboard", "键盘", "kbd"]),
            (.mouse, ["mouse", "鼠标"]),
            (.speaker, ["speaker", "sound", "音箱", "bose", "sonos", "homepod"]),
            (.phone, ["iphone", "phone", "手机", "pixel", "redmi", "huawei", "mi "]),
            (.printer, ["printer", "打印"]),
            (.health, ["thermo", "血压", "scale", "体重", "glucose", "oximeter", "体温"]),
            (.sensor, ["sensor", "传感器", "beacon", "iot"]),
            (.power, ["power", "battery", "充电", "powerbank"]),
            (.car, ["car", "obd", "车", "tesla"]),
            (.tag, ["tile", "airtag", "追踪", "tracker", "smarttag"])
        ]
        for (kind, keys) in table where keys.contains(where: { raw.contains($0) }) {
            return kind
        }
        return .unknown
    }

    static func from(_ raw: String) -> DeviceKind { DeviceKind(rawValue: raw) ?? .unknown }
}

struct FoundDevice: Identifiable, Hashable {
    let address: String
    var name: String?
    var rssi: Int
    var kind: DeviceKind

    var id: String { address }

    var displayName: String {
        let trimmed = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "未命名设备" : trimmed
    }

    var meters: Double {
        pow(10.0, Double(-59 - rssi) / 20.0)
    }

    var distanceText: String {
        let m = meters
        if m < 1 { return String(format: "约 %d cm", Int(m * 100)) }
        if m < 10 { return String(format: "约 %.1f m", m) }
        return "约 \(Int(m)) m"
    }
}

final class BleScanner: NSObject, ObservableObject, CBCentralManagerDelegate {
    @Published var devices: [FoundDevice] = []
    @Published var scanning = false
    @Published var poweredOn = false
    @Published var message: String?
    @Published var activeSession: GattSession?

    private var central: CBCentralManager!
    private var peripherals: [String: CBPeripheral] = [:]
    private var map: [String: FoundDevice] = [:]
    private var pendingSession: GattSession?

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        poweredOn = central.state == .poweredOn
        if !poweredOn {
            scanning = false
            switch central.state {
            case .unauthorized:
                message = "蓝牙权限被拒绝，去「设置」里打开"
            case .poweredOff:
                message = "蓝牙未打开"
            case .unsupported:
                message = "这台设备不支持蓝牙"
            default:
                message = nil
            }
        } else {
            message = nil
        }
    }

    func start() {
        guard central.state == .poweredOn else {
            message = "蓝牙未开启或未授权"
            return
        }
        map.removeAll()
        peripherals.removeAll()
        devices = []
        message = nil
        scanning = true
        central.scanForPeripherals(withServices: nil,
                                   options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
    }

    func stop() {
        central.stopScan()
        scanning = false
    }

    func clear() {
        map.removeAll()
        devices = []
    }

    func centralManager(_ central: CBCentralManager,
                        didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any],
                        rssi RSSI: NSNumber) {
        let address = peripheral.identifier.uuidString
        peripherals[address] = peripheral
        let advName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let raw = peripheral.name ?? advName
        let previous = map[address]
        let name: String? = (raw?.isEmpty == false) ? raw : previous?.name
        map[address] = FoundDevice(address: address,
                                   name: name,
                                   rssi: RSSI.intValue,
                                   kind: previous?.kind ?? DeviceKind.guess(name))
        devices = map.values.sorted { $0.rssi > $1.rssi }
    }

    func makeSession(for device: FoundDevice) -> GattSession? {
        guard let peripheral = peripherals[device.address] else { return nil }
        let session = GattSession(central: central, peripheral: peripheral)
        pendingSession = session
        activeSession = session
        return session
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        pendingSession?.markConnected()
    }

    func centralManager(_ central: CBCentralManager,
                        didFailToConnect peripheral: CBPeripheral,
                        error: Error?) {
        pendingSession?.markFailed(error?.localizedDescription ?? "连接失败")
    }

    func centralManager(_ central: CBCentralManager,
                        didDisconnectPeripheral peripheral: CBPeripheral,
                        error: Error?) {
        pendingSession?.markDisconnected()
    }
}
