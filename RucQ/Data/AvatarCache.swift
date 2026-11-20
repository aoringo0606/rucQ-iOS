import Foundation
import UIKit

actor AvatarCache {
    static let shared = AvatarCache()

    private let dir: URL
    private var memory: [String: UIImage] = [:]
    private var inFlight: [String: Task<UIImage?, Never>] = [:]
    private let maxAge: TimeInterval = 7 * 24 * 60 * 60

    init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        dir = base.appending(path: "avatars", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    func image(for userId: String) async -> UIImage? {
        if let m = memory[userId] { return m }
        let file = dir.appending(path: userId.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? userId)
        let attrs = try? FileManager.default.attributesOfItem(atPath: file.path)
        let modified = attrs?[.modificationDate] as? Date
        let cached = (try? Data(contentsOf: file)).flatMap(UIImage.init(data:))
        if let cached, let modified, Date.now.timeIntervalSince(modified) < maxAge {
            memory[userId] = cached
            return cached
        }
        if let task = inFlight[userId] { return await task.value ?? cached }
        let task = Task<UIImage?, Never> {
            var comps = URLComponents(string: "https://image-proxy.trap.jp/icon/\(userId)")!
            comps.queryItems = [.init(name: "width", value: "128"), .init(name: "height", value: "128"), .init(name: "format", value: "webp")]
            guard let (data, resp) = try? await URLSession.shared.data(from: comps.url!),
                  (resp as? HTTPURLResponse)?.statusCode == 200,
                  let img = UIImage(data: data) else { return nil }
            try? data.write(to: file, options: .atomic)
            return img
        }
        inFlight[userId] = task
        let result = await task.value
        inFlight[userId] = nil
        if let result { memory[userId] = result; return result }
        if let cached { memory[userId] = cached }
        return cached
    }
}
