import Foundation
import CoreBluetooth

struct GattCharacteristic: Identifiable {
    let uuid: String
    let service: String
    let properties: CBCharacteristicProperties
    var value: String?

    var id: String { uuid }

    var readable: Bool { properties.contains(.read) }
    var writable: Bool {
        properties.contains(.write) || properties.contains(.writeWithoutResponse)
    }
    var notifying: Bool { properties.contains(.notify) || properties.contains(.indicate) }

    var propertyText: String {
        var parts: [String] = []
        if readable { parts.append("读") }
        if writable { parts.append("写") }
        if notifying { parts.append("订阅") }
        return parts.isEmpty ? "—" : parts.joined(separator: " / ")
    }
}

struct GattService: Identifiable {
    let uuid: String
    var chars: [GattCharacteristic]

    var id: String { uuid }
}

final class GattSession: NSObject, ObservableObject, CBPeripheralDelegate {
    @Published var connecting = false
    @Published var connected = false
    @Published var services: [GattService] = []
    @Published var message: String?

    private let central: CBCentralManager
    let peripheral: CBPeripheral
    private var storage: [String: CBCharacteristic] = [:]

    init(central: CBCentralManager, peripheral: CBPeripheral) {
        self.central = central
        self.peripheral = peripheral
        super.init()
        peripheral.delegate = self
    }

    func connect() {
        connecting = true
        message = nil
        central.connect(peripheral, options: nil)
    }

    func disconnect() {
        central.cancelPeripheralConnection(peripheral)
        connected = false
        connecting = false
        services = []
    }

    func markConnected() {
        connecting = false
        connected = true
        peripheral.discoverServices(nil)
    }

    func markFailed(_ text: String) {
        connecting = false
        message = text
    }

    func markDisconnected() {
        connected = false
        connecting = false
        services = []
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let list = peripheral.services else { return }
        if list.isEmpty {
            message = "这个设备没有可读的服务"
        }
        for service in list {
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didDiscoverCharacteristicsFor service: CBService,
                    error: Error?) {
        let serviceID = service.uuid.uuidString.uppercased()
        let chars: [GattCharacteristic] = (service.characteristics ?? []).map { c in
            let key = c.uuid.uuidString.uppercased()
            storage[key] = c
            return GattCharacteristic(uuid: key,
                                      service: serviceID,
                                      properties: c.properties,
                                      value: nil)
        }
        services.removeAll { $0.uuid == serviceID }
        services.append(GattService(uuid: serviceID, chars: chars))
        services.sort { $0.uuid < $1.uuid }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didUpdateValueFor characteristic: CBCharacteristic,
                    error: Error?) {
        guard let data = characteristic.value else { return }
        let hex = data.map { String(format: "%02X", $0) }.joined(separator: " ")
        let text = (String(data: data, encoding: .utf8) ?? "")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
        let value = text.isEmpty ? hex : "\(hex)  |  \(text)"
        let key = characteristic.uuid.uuidString.uppercased()
        for i in services.indices {
            if let j = services[i].chars.firstIndex(where: { $0.uuid == key }) {
                services[i].chars[j].value = value
            }
        }
    }

    func read(_ uuid: String) {
        guard let c = storage[uuid] else { return }
        peripheral.readValue(for: c)
    }

    func write(_ uuid: String, text: String) {
        guard let c = storage[uuid], let data = text.data(using: .utf8) else { return }
        let type: CBCharacteristicWriteType = c.properties.contains(.write) ? .withResponse : .withoutResponse
        peripheral.writeValue(data, for: c, type: type)
    }

    func toggleNotify(_ uuid: String) {
        guard let c = storage[uuid] else { return }
        peripheral.setNotifyValue(!c.isNotifying, for: c)
    }

    func characteristicName(_ uuid: String) -> String? {
        let key = String(uuid.prefix(8)).lowercased()
        let table: [String: String] = [
            "00002a00": "设备名称",
            "00002a01": "外观",
            "00002a04": "首选连接参数",
            "00002a05": "服务变更",
            "00002a19": "电量",
            "00002a24": "型号",
            "00002a25": "序列号",
            "00002a26": "固件版本",
            "00002a27": "硬件版本",
            "00002a28": "软件版本",
            "00002a29": "厂商名称",
            "00002a2b": "时间",
            "00002a6e": "温度",
            "00002a37": "心率测量",
            "00002a38": "身体感知位置",
            "00002a18": "血糖",
            "00002a35": "血压"
        ]
        return table[key]
    }

    static func serviceName(_ uuid: String) -> String {
        let key = String(uuid.prefix(8)).lowercased()
        let table: [String: String] = [
            "00001800": "通用访问",
            "00001801": "通用属性",
            "0000180a": "设备信息",
            "0000180f": "电池服务",
            "0000180d": "心率服务",
            "00001809": "健康温度",
            "00001810": "血压",
            "0000181c": "用户数据",
            "00001812": "人机接口",
            "0000fe95": "小米生态"
        ]
        return table[key] ?? "自定义服务"
    }
}
