import Foundation
import UIKit

final class ScanStore: ObservableObject {
    static let shared = ScanStore()

    struct Item {
        let id: String
        let settings: String
        let url: URL
    }

    @Published private(set) var pageCount: Int = 0
    @Published private(set) var bytes: Int = 0
    @Published private(set) var lastIssue: String?

    private let folder: URL
    private let manifestURL: URL
    private var items: [Item] = []
    private let io = DispatchQueue(label: "com.ouerjia.toolbox.scanstore")

    private static let manifestVersion = 2

    private init() {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        folder = base.appendingPathComponent("scan", isDirectory: true)
        manifestURL = folder.appendingPathComponent("manifest.json")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            lastIssue = "缓存目录建不起来：\(error.localizedDescription)"
        }
        _ = reload()
    }

    // MARK: 读

    @discardableResult
    func reload() -> String? {
        var issue: String?
        io.sync {
            let result = Self.readManifest(folder: folder)
            items = result.items
            issue = result.issue
            if let hint = result.issue {
                lastIssue = hint
            } else {
                lastIssue = nil
            }
            publishSizes()
            if result.dropped > 0 {
                writeManifest()
            }
        }
        return issue
    }

    func storedPages() -> [Item] {
        io.sync { items }
    }

    // MARK: 写

    @discardableResult
    func save(id: String, settings: String, imageData: Data?) -> String? {
        var issue: String?
        io.sync {
            if let data = imageData {
                do {
                    try data.write(to: fileURL(id), options: .atomic)
                } catch {
                    issue = "这一页没存住（可能是空间不足）：\(error.localizedDescription)"
                    return
                }
            }
            if let index = items.firstIndex(where: { $0.id == id }) {
                let old = items[index]
                items[index] = Item(id: id, settings: settings, url: old.url)
            } else if imageData != nil {
                items.append(Item(id: id, settings: settings, url: fileURL(id)))
            } else {
                issue = "这一页既没有原图也没有旧记录，没法存档"
                return
            }
            if let manifestIssue = writeManifest() { issue = manifestIssue }
            publishSizes()
        }
        return issue
    }

    @discardableResult
    func updateSettings(id: String, settings: String) -> String? {
        var issue: String?
        io.sync {
            guard let index = items.firstIndex(where: { $0.id == id }) else {
                issue = "这一页已经不在页库里了"
                return
            }
            let old = items[index]
            items[index] = Item(id: id, settings: settings, url: old.url)
            issue = writeManifest()
        }
        return issue
    }

    @discardableResult
    func delete(id: String) -> String? {
        var issue: String?
        io.sync {
            items.removeAll { $0.id == id }
            let url = fileURL(id)
            if FileManager.default.fileExists(atPath: url.path) {
                do {
                    try FileManager.default.removeItem(at: url)
                } catch {
                    issue = "页记录删了，但图片没删掉：\(error.localizedDescription)"
                }
            }
            if let manifestIssue = writeManifest() { issue = manifestIssue }
            publishSizes()
        }
        return issue
    }

    @discardableResult
    func reorder(ids: [String]) -> String? {
        var issue: String?
        io.sync {
            var ordered: [Item] = []
            for id in ids {
                if let item = items.first(where: { $0.id == id }) {
                    ordered.append(item)
                }
            }
            let missing = items.filter { item in !ids.contains(item.id) }
            items = ordered + missing
            issue = writeManifest()
        }
        return issue
    }

    @discardableResult
    func clear() -> String? {
        var issue: String?
        io.sync {
            guard let list = try? FileManager.default.contentsOfDirectory(at: folder,
                                                                         includingPropertiesForKeys: nil) else {
                issue = "读不到缓存目录，没法清"
                return
            }
            var failed = 0
            for url in list where url != manifestURL {
                do {
                    try FileManager.default.removeItem(at: url)
                } catch {
                    failed += 1
                }
            }
            items = []
            do {
                try FileManager.default.removeItem(at: manifestURL)
            } catch {
            }
            publishSizes()
            if failed > 0 {
                issue = "有 \(failed) 张图没清掉，可以再点一次"
            }
        }
        return issue
    }

    // MARK: 内部

    private func fileURL(_ id: String) -> URL {
        folder.appendingPathComponent(id).appendingPathExtension("jpg")
    }

    private func writeManifest() -> String? {
        let payload: [String: Any] = [
            "version": Self.manifestVersion,
            "pages": items.map { ["id": $0.id, "settings": $0.settings] }
        ]
        do {
            let data = try JSONSerialization.data(withJSONObject: payload)
            try data.write(to: manifestURL, options: .atomic)
            return nil
        } catch {
            return "页库清单没写进去，下次打开可能少页：\(error.localizedDescription)"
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

    private static func readManifest(folder: URL) -> (items: [Item], issue: String?, dropped: Int) {
        let url = folder.appendingPathComponent("manifest.json")
        guard FileManager.default.fileExists(atPath: url.path) else {
            return ([], nil, 0)
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            return ([], "页库清单读不出来：\(error.localizedDescription)", 0)
        }

        var raw: [[String: Any]] = []
        if let object = try? JSONSerialization.jsonObject(with: data) {
            if let dict = object as? [String: Any], let pages = dict["pages"] as? [[String: Any]] {
                raw = pages
            } else if let array = object as? [[String: Any]] {
                raw = array      // v1：直接是数组
            } else {
                return ([], "页库清单格式不对，先按空的处理", 0)
            }
        } else {
            return ([], "页库清单损坏，先按空的处理", 0)
        }

        var result: [Item] = []
        var seen = Set<String>()
        var dropped = 0

        for entry in raw {
            guard let id = entry["id"] as? String,
                  !id.isEmpty,
                  id.rangeOfCharacter(from: CharacterSet(charactersIn: "/\\:") ) == nil,
                  !seen.contains(id) else {
                dropped += 1
                continue
            }
            let settings = entry["settings"] as? String ?? "{}"
            let file = folder.appendingPathComponent(id).appendingPathExtension("jpg")
            guard FileManager.default.fileExists(atPath: file.path) else {
                dropped += 1          // 图没了：顺手从清单里摘掉
                continue
            }
            seen.insert(id)
            result.append(Item(id: id, settings: settings, url: file))
        }

        let issue = dropped > 0 ? "有 \(dropped) 页的记录图对不上，已清理" : nil
        return (result, issue, dropped)
    }
}
