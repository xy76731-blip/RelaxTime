import Foundation
import Combine

// 單一作物在土地上的狀態
struct CropPlotState: Codable {
    var x: Int
    var y: Int
    var cropName: String
    var elapsed: Int
    var total: Int
    
    var isReady: Bool { elapsed >= total }
    
    // 依據進度回傳 1~3 階段
    var stage: Int {
        let ratio = Double(elapsed) / Double(max(1, total))
        if ratio < 0.33 { return 1 }   // 剛種下：grass1.png
        if ratio < 0.66 { return 2 }   // 過一陣子：grass2.png
        return 3                       // 再過一陣子 / 完全體：grass3.png
    }
    
    // 對應 Assets/{作物}1.png、{作物}2.png、{作物}3.png
    var stageImageName: String {
        return "\(cropName)\(stage)"
    }
}

// 地圖物件紀錄（可被長按移動）
struct SavedMapEntry: Codable {
    var id: String
    var x: Int
    var y: Int
    var imageName: String
    var eventName: String
}

// 使用者專屬完整存檔結構（放進 Documents/user_data.json）
struct UserSaveData: Codable {
    var gold: Int = 100
    var resources: [String: Int] = [:]
    var plots: [String: CropPlotState] = [:]
    var mapEntries: [SavedMapEntry]? = nil
}

class GameDataManager: ObservableObject {
    static let shared = GameDataManager()
    
    // 中文名稱對照表（未來新增作物加在這裡）
    static let cropChineseNames: [String: String] = [
        "wheat": "小麥",
        "strawberry": "草莓",
        "grass": "牧草"
    ]
    
    static func chineseName(for crop: String) -> String {
        return cropChineseNames[crop] ?? crop
    }
    
    // 時間格式化：超過 60 秒顯示「X 分鐘」，超過 1 小時顯示「X 小時 Y 分鐘」
    static func formatTime(seconds: Int) -> String {
        let s = max(0, seconds)
        if s >= 3600 {
            let h = s / 3600
            let m = (s % 3600) / 60
            return m > 0 ? "\(h) 小時 \(m) 分鐘" : "\(h) 小時"
        } else if s >= 60 {
            let m = s / 60
            let rem = s % 60
            return rem > 0 ? "\(m) 分 \(rem) 秒" : "\(m) 分鐘"
        } else {
            return "\(s) 秒"
        }
    }
    
    @Published var cropDurations: [String: Int] = [:]
    @Published var gold: Int = 100
    @Published var resources: [String: Int] = [:]
    @Published var plots: [String: CropPlotState] = [:]
    @Published var mapEntries: [SavedMapEntry] = []
    
    private var timer: AnyCancellable?
    
    private var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var saveFileURL: URL {
        documentsURL.appendingPathComponent("user_data.json")
    }
    
    init() {
        loadCropList()
        loadUserData()
        startTicker()
    }
    
    // 1. 讀取唯讀的 Assets/List.txt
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
        if cropDurations.isEmpty {
            cropDurations = ["wheat": 120, "strawberry": 10800]
        }
    }
    
    // 2. 讀取使用者專屬存檔 user_data.json
    private func loadUserData() {
        if let data = try? Data(contentsOf: saveFileURL),
           let decoded = try? JSONDecoder().decode(UserSaveData.self, from: data) {
            self.gold = decoded.gold
            self.resources = decoded.resources
            self.plots = decoded.plots
            if let savedMap = decoded.mapEntries, !savedMap.isEmpty {
                self.mapEntries = savedMap
                return
            }
        }
        // 第一次遊玩或尚未儲存過地圖時，從預設 map_data.txt 載入
        loadDefaultMapData()
    }
    
    // 3. 儲存使用者專屬存檔 user_data.json
    func saveUserData() {
        let payload = UserSaveData(
            gold: gold,
            resources: resources,
            plots: plots,
            mapEntries: mapEntries
        )
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: saveFileURL, options: .atomic)
        }
    }
    
    // 讀取預設 Assets/map_data.txt
    private func loadDefaultMapData() {
        mapEntries.removeAll()
        guard let path = Bundle.main.path(forResource: "map_data", ofType: "txt"),
              let content = try? String(contentsOfFile: path, encoding: .utf8) else { return }
        
        for (idx, rawLine) in content.components(separatedBy: .newlines).enumerated() {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("#") { continue }
            let parts = line.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            guard parts.count >= 4,
                  let x = Int(parts[0]),
                  let y = Int(parts[1]) else { continue }
            
            mapEntries.append(SavedMapEntry(
                id: "\(parts[2])_\(x)_\(y)_\(idx)",
                x: x,
                y: y,
                imageName: parts[2],
                eventName: parts[3]
            ))
        }
        saveUserData()
    }
    
    // 長按移動地圖物件（土地或倉庫）
    func moveMapEntry(id: String, toX newX: Int, toY newY: Int) {
        guard let index = mapEntries.firstIndex(where: { $0.id == id }) else { return }
        let oldX = mapEntries[index].x
        let oldY = mapEntries[index].y
        if oldX == newX && oldY == newY { return }
        
        mapEntries[index].x = newX
        mapEntries[index].y = newY
        
        // 如果這塊土地上有種植作物，一起搬移它的種植進度紀錄
        let oldKey = "\(oldX),\(oldY)"
        let newKey = "\(newX),\(newY)"
        if var plot = plots.removeValue(forKey: oldKey) {
            plot.x = newX
            plot.y = newY
            plots[newKey] = plot
        }
        saveUserData()
    }
    
    // 增加金幣
    func addGold(_ amount: Int) {
        gold += amount
        saveUserData()
    }
    
    // 種植作物
    func plantCrop(x: Int, y: Int, cropName: String) {
        let total = cropDurations[cropName] ?? 120
        let key = "\(x),\(y)"
        plots[key] = CropPlotState(x: x, y: y, cropName: cropName, elapsed: 0, total: total)
        saveUserData()
    }
    
    // 收成作物
    func harvestCrop(x: Int, y: Int) {
        let key = "\(x),\(y)"
        guard let plot = plots[key], plot.isReady else { return }
        resources[plot.cropName, default: 0] += 1
        plots.removeValue(forKey: key)
        saveUserData()
    }
    
    // 每秒推進所有種植中作物的時間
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
                    self.saveUserData()
                }
            }
    }
}
