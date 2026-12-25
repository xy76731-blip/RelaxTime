import Foundation
import Combine

struct CropPlotState {
    let x: Int
    let y: Int
    let cropName: String
    var elapsed: Int
    let total: Int
    
    var isReady: Bool { elapsed >= total }
}

class GameDataManager: ObservableObject {
    static let shared = GameDataManager()
    
    // 作物總時間表（讀取自 Assets/List.txt）
    @Published var cropDurations: [String: Int] = [:]
    // 每塊土地的即時種植狀態（永久保存於 Documents/time.txt）
    @Published var plots: [String: CropPlotState] = [:]
    // 倉庫資源數量（永久保存於 Documents/resources.txt）
    @Published var resources: [String: Int] = [:]
    
    private var timer: AnyCancellable?
    
    private var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var timeFileURL: URL { documentsURL.appendingPathComponent("time.txt") }
    private var resourcesFileURL: URL { documentsURL.appendingPathComponent("resources.txt") }
    
    init() {
        loadCropList()
        loadTimeFile()
        loadResourcesFile()
        startTicker()
    }
    
    // 1. 讀取 Assets/List.txt
    private func loadCropList() {
        cropDurations.removeAll()
        if let path = Bundle.main.path(forResource: "List", ofType: "txt"),
           let content = try? String(contentsOfFile: path, encoding: .utf8) {
            for raw in content.components(separatedBy: .newlines) {
                let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if line.isEmpty || line.hasPrefix("#") { continue }
                let parts = line.split(whereSeparator: { $0.isWhitespace }).map(String.init)
                if parts.count >= 2, let sec = Int(parts[1]) {
                    cropDurations[parts[0]] = sec
                }
            }
        }
        // 保底預設值
        if cropDurations.isEmpty {
            cropDurations = ["wheat": 120, "strawberry": 10800]
        }
    }
    
    // 2. 讀取 Documents/time.txt（格式：1 1 wheat 1/120）
    private func loadTimeFile() {
        plots.removeAll()
        guard let content = try? String(contentsOf: timeFileURL, encoding: .utf8) else { return }
        for raw in content.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }
            let parts = line.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            if parts.count >= 4,
               let x = Int(parts[0]),
               let y = Int(parts[1]) {
                let crop = parts[2]
                let timeParts = parts[3].split(separator: "/").compactMap { Int($0) }
                if timeParts.count == 2 {
                    let key = "\(x),\(y)"
                    plots[key] = CropPlotState(x: x, y: y, cropName: crop, elapsed: timeParts[0], total: timeParts[1])
                }
            }
        }
    }
    
    // 3. 寫入 Documents/time.txt（永久保存，不可洗掉）
    private func saveTimeFile() {
        let lines = plots.values
            .sorted { ($0.x, $0.y) < ($1.x, $1.y) }
            .map { "\($0.x) \($0.y) \($0.cropName) \($0.elapsed)/\($0.total)" }
        let content = lines.joined(separator: "\n")
        try? content.write(to: timeFileURL, atomically: true, encoding: .utf8)
    }
    
    // 4. 讀取 Documents/resources.txt（格式：wheat 5）
    private func loadResourcesFile() {
        resources.removeAll()
        guard let content = try? String(contentsOf: resourcesFileURL, encoding: .utf8) else { return }
        for raw in content.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty { continue }
            let parts = line.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            if parts.count >= 2, let count = Int(parts[1]) {
                resources[parts[0]] = count
            }
        }
    }
    
    // 5. 寫入 Documents/resources.txt
    private func saveResourcesFile() {
        let lines = resources.keys.sorted().map { "\($0) \(resources[$0] ?? 0)" }
        let content = lines.joined(separator: "\n")
        try? content.write(to: resourcesFileURL, atomically: true, encoding: .utf8)
    }
    
    // 每秒自動推進所有已種植土地的計時，並保存至 time.txt
    private func startTicker() {
        timer = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self = self else { return }
                var changed = false
                for (key, var plot) in self.plots {
                    if plot.elapsed < plot.total {
                        plot.elapsed += 1
                        self.plots[key] = plot
                        changed = true
                    }
                }
                if changed {
                    self.saveTimeFile()
                }
            }
    }
    
    // 種植作物
    func plantCrop(x: Int, y: Int, cropName: String) {
        let total = cropDurations[cropName] ?? 120
        let key = "\(x),\(y)"
        plots[key] = CropPlotState(x: x, y: y, cropName: cropName, elapsed: 0, total: total)
        saveTimeFile()
    }
    
    // 收成作物（加入倉庫資源清單，並移除該格種植紀錄）
    func harvestCrop(x: Int, y: Int) {
        let key = "\(x),\(y)"
        guard let plot = plots[key], plot.isReady else { return }
        resources[plot.cropName, default: 0] += 1
        plots.removeValue(forKey: key)
        saveTimeFile()
        saveResourcesFile()
    }
}
