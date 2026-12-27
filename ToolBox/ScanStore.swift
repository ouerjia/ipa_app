import Foundation
import UIKit

/// 扫描页库：把每页的原始照片（压缩到 1800 px 的 JPEG）和编辑参数落到 App 沙盒，
/// 下次进「文档扫描」自动带回，可继续改、也可单页删除。
final class ScanStore: ObservableObject {
    static let shared = ScanStore()

    struct Item {
        let id: String
        let settings: String
        let url: URL
    }

    @Published private(set) var pageCount: Int = 0
    @Published private(set) var bytes: Int = 0

    private let folder: URL
    private let manifestURL: URL
    private var items: [Item] = []
    private let io = DispatchQueue(label: "com.ouerjia.toolbox.scanstore")

    private init() {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        folder = base.appendingPathComponent("scan", isDirectory: true)
        manifestURL = folder.appendingPathComponent("manifest.json")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        reload()
    }

    // MARK: 读

    func reload() {
        io.sync {
            items = Self.readManifest(folder: folder)
            publishSizes()
        }
    }

    /// 按存档顺序取出所有页（含图片地址）
    func storedPages() -> [Item] {
        io.sync { items }
    }

    // MARK: 写

    func save(id: String, settings: String, imageData: Data?) {
        io.sync {
            if let data = imageData {
                try? data.write(to: fileURL(id), options: .atomic)
            }
            if let index = items.firstIndex(where: { $0.id == id }) {
                let old = items[index]
                items[index] = Item(id: id, settings: settings, url: old.url)
            } else if imageData != nil {
                items.append(Item(id: id, settings: settings, url: fileURL(id)))
            } else {
                return   // 没有原图也没有旧记录，存不了
            }
            writeManifest()
            publishSizes()
        }
    }

    func updateSettings(id: String, settings: String) {
        io.sync {
            guard let index = items.firstIndex(where: { $0.id == id }) else { return }
            let old = items[index]
            items[index] = Item(id: id, settings: settings, url: old.url)
            writeManifest()
        }
    }

    func delete(id: String) {
        io.sync {
            items.removeAll { $0.id == id }
            try? FileManager.default.removeItem(at: fileURL(id))
            writeManifest()
            publishSizes()
        }
    }

    func reorder(ids: [String]) {
        io.sync {
            var ordered: [Item] = []
            for id in ids {
                if let item = items.first(where: { $0.id == id }) {
                    ordered.append(item)
                }
            }
            let missing = items.filter { item in !ids.contains(item.id) }
            items = ordered + missing
            writeManifest()
        }
    }

    func clear() {
        io.sync {
            if let list = try? FileManager.default.contentsOfDirectory(at: folder,
                                                                      includingPropertiesForKeys: nil) {
                for url in list { try? FileManager.default.removeItem(at: url) }
            }
            items = []
            publishSizes()
        }
    }

    // MARK: 内部

    private func fileURL(_ id: String) -> URL {
        folder.appendingPathComponent(id).appendingPathExtension("jpg")
    }

    private func writeManifest() {
        let payload = items.map { ["id": $0.id, "settings": $0.settings] }
        if let data = try? JSONSerialization.data(withJSONObject: payload) {
            try? data.write(to: manifestURL, options: .atomic)
        }
    }

    private func publishSizes() {
        let count = items.count
        let size = items.reduce(0) { partial, item in
            partial + ((try? FileManager.default.attributesOfItem(atPath: item.url.path))?[.size] as? Int ?? 0)
        }
        DispatchQueue.main.async {
            self.pageCount = count
            self.bytes = size
        }
    }

    private static func readManifest(folder: URL) -> [Item] {
        let url = folder.appendingPathComponent("manifest.json")
        guard let data = try? Data(contentsOf: url),
              let raw = try? JSONSerialization.jsonObject(with: data) as? [[String: String]] else {
            return []
        }
        var result: [Item] = []
        for entry in raw {
            guard let id = entry["id"], let settings = entry["settings"] else { continue }
            let file = folder.appendingPathComponent(id).appendingPathExtension("jpg")
            guard FileManager.default.fileExists(atPath: file.path) else { continue }
            result.append(Item(id: id, settings: settings, url: file))
        }
        return result
    }
}
