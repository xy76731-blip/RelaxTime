import Foundation
import Combine

// 貨物清單資料（讀取自 Assets/goods.txt）
struct GoodsInfo: Codable {
    let id: String
    let name: String
    let price: Int
    let exp: Int
    let description: String
}

// 單一訂單資料（九宮格）
struct FarmOrder: Codable, Identifiable {
    var id: String = UUID().uuidString
    var sourceName: String      // 貨源，例如：阿明雜貨鋪
    var itemId: String          // 所需貨物英文代號，例如：wheat
    var amount: Int             // 所需數量
    var rewardGold: Int         // 報酬金幣
    var rewardExp: Int          // 報酬經驗
}

// 單一作物在土地上的狀態
struct CropPlotState: Codable {
    var x: Int
    var y: Int
    var cropName: String
    var elapsed: Int
    var total: Int
    
    var isReady: Bool { elapsed >= total }
    
    var stage: Int {
        let ratio = Double(elapsed) / Double(max(1, total))
        if ratio < 0.33 { return 1 }
        if ratio < 0.66 { return 2 }
        return 3
    }
    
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

// 使用者專屬完整存檔結構（Documents/user_data.json）
struct UserSaveData: Codable {
    var gold: Int = 100
    var level: Int = 1
    var exp: Int = 0
    var resources: [String: Int] = [:]
    var plots: [String: CropPlotState] = [:]
    var mapEntries: [SavedMapEntry]? = nil
    var orders: [FarmOrder]? = nil
}

class GameDataManager: ObservableObject {
    static let shared = GameDataManager()
    
    // 預設與外部載入的資料表
    @Published var goodsDict: [String: GoodsInfo] = [:]
    @Published var levelRequirements: [Int: Int] = [:]
    @Published var orderSources: [String] = []
    @Published var cropDurations: [String: Int] = [:]
    
    // 玩家即時狀態
    @Published var gold: Int = 100
    @Published var level: Int = 1
    @Published var exp: Int = 0
    @Published var resources: [String: Int] = [:]
    @Published var plots: [String: CropPlotState] = [:]
    @Published var mapEntries: [SavedMapEntry] = []
    @Published var orders: [FarmOrder] = []
    
    private var timer: AnyCancellable?
    
    private var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var saveFileURL: URL {
        documentsURL.appendingPathComponent("user_data.json")
    }
    
    init() {
        loadGoodsList()
        loadLevelList()
        loadOrderSources()
        loadCropList()
        loadUserData()
        if orders.count < 9 {
            refillOrders()
        }
        startTicker()
    }
    
    // MARK: - 查詢輔助
    static func chineseName(for crop: String) -> String {
        return shared.goodsDict[crop]?.name ?? crop
    }
    
    func goodsInfo(for id: String) -> GoodsInfo {
        return goodsDict[id] ?? GoodsInfo(id: id, name: id, price: 10, exp: 5, description: "這是\(id)。")
    }
    
    func expRequiredForCurrentLevel() -> Int {
        return levelRequirements[level] ?? (level * 500)
    }
    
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
    
    // MARK: - 讀取外部 Assets 文字清單
    private func loadGoodsList() {
        goodsDict.removeAll()
        if let path = Bundle.main.path(forResource: "goods", ofType: "txt"),
           let content = try? String(contentsOfFile: path, encoding: .utf8) {
            for raw in content.components(separatedBy: .newlines) {
                let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if line.isEmpty || line.hasPrefix("#") { continue }
                let parts = line.split(whereSeparator: { $0.isWhitespace }).map(String.init)
                if parts.count >= 5, let price = Int(parts[2]), let exp = Int(parts[3]) {
                    let desc = parts[4...].joined(separator: " ")
                    goodsDict[parts[0]] = GoodsInfo(id: parts[0], name: parts[1], price: price, exp: exp, description: desc)
                }
            }
        }
        if goodsDict.isEmpty {
            goodsDict = [
                "wheat": GoodsInfo(id: "wheat", name: "小麥", price: 10, exp: 5, description: "金黃色的基礎農作物。"),
                "strawberry": GoodsInfo(id: "strawberry", name: "草莓", price: 120, exp: 40, description: "香甜多汁的草莓。"),
                "grass": GoodsInfo(id: "grass", name: "牧草", price: 5, exp: 2, description: "翠綠的牧草。"),
                "bread": GoodsInfo(id: "bread", name: "麵包", price: 35, exp: 15, description: "香噴噴的麵包。")
            ]
        }
    }
    
    private func loadLevelList() {
        levelRequirements.removeAll()
        if let path = Bundle.main.path(forResource: "lv", ofType: "txt"),
           let content = try? String(contentsOfFile: path, encoding: .utf8) {
            for raw in content.components(separatedBy: .newlines) {
                let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if line.isEmpty || line.hasPrefix("#") { continue }
                let parts = line.split(whereSeparator: { $0.isWhitespace }).map(String.init)
                if parts.count >= 2, let lv = Int(parts[0]), let req = Int(parts[1]) {
                    levelRequirements[lv] = req
                }
            }
        }
        if levelRequirements.isEmpty {
            levelRequirements = [1: 100, 2: 500, 3: 700]
        }
    }
    
    private func loadOrderSources() {
        orderSources.removeAll()
        if let path = Bundle.main.path(forResource: "orders_sample", ofType: "txt"),
           let content = try? String(contentsOfFile: path, encoding: .utf8) {
            for raw in content.components(separatedBy: .newlines) {
                let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if line.isEmpty || line.hasPrefix("#") { continue }
                orderSources.append(line)
            }
        }
        if orderSources.isEmpty {
            orderSources = ["阿明雜貨鋪", "陽光麵包坊", "小美花店", "老王農場", "幸福市集", "村口餐館", "森林小舖", "港口貿易商", "鎮長官邸"]
        }
    }
    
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
    
    // MARK: - 讀取與寫入使用者專屬存檔
    private func loadUserData() {
        if let data = try? Data(contentsOf: saveFileURL),
           let decoded = try? JSONDecoder().decode(UserSaveData.self, from: data) {
            self.gold = decoded.gold
            self.level = decoded.level
            self.exp = decoded.exp
            self.resources = decoded.resources
            self.plots = decoded.plots
            if let savedOrders = decoded.orders {
                self.orders = savedOrders
            }
            if let savedMap = decoded.mapEntries, !savedMap.isEmpty {
                self.mapEntries = savedMap
                return
            }
        }
        loadDefaultMapData()
    }
    
    func saveUserData() {
        let payload = UserSaveData(
            gold: gold,
            level: level,
            exp: exp,
            resources: resources,
            plots: plots,
            mapEntries: mapEntries,
            orders: orders
        )
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: saveFileURL, options: .atomic)
        }
    }
    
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
    
    // MARK: - 經濟與經驗值
    func addGold(_ amount: Int) {
        gold += amount
        saveUserData()
    }
    
    func addExp(_ amount: Int) {
        exp += amount
        while exp >= expRequiredForCurrentLevel() {
            exp -= expRequiredForCurrentLevel()
            level += 1
        }
        saveUserData()
    }
    
    // 從倉庫賣出貨物
    func sellItem(id: String, count: Int = 1) {
        let current = resources[id] ?? 0
        guard current >= count else { return }
        let info = goodsInfo(for: id)
        resources[id] = current - count
        if resources[id] == 0 {
            resources.removeValue(forKey: id)
        }
        gold += info.price * count
        addExp(info.exp * count)
        saveUserData()
    }
    
    // MARK: - 訂單系統（九宮格）
    func refillOrders() {
        let allItems = Array(goodsDict.keys)
        guard !allItems.isEmpty else { return }
        while orders.count < 9 {
            let source = orderSources.randomElement() ?? "某某商鋪"
            let itemId = allItems.randomElement() ?? "wheat"
            let amount = Int.random(in: 1...3)
            let info = goodsInfo(for: itemId)
            let rewardGold = info.price * amount + Int.random(in: 5...20)
            let rewardExp = info.exp * amount + 5
            orders.append(FarmOrder(
                sourceName: source,
                itemId: itemId,
                amount: amount,
                rewardGold: rewardGold,
                rewardExp: rewardExp
            ))
        }
        saveUserData()
    }
    
    func completeOrder(orderId: String) {
        guard let idx = orders.firstIndex(where: { $0.id == orderId }) else { return }
        let order = orders[idx]
        let owned = resources[order.itemId] ?? 0
        guard owned >= order.amount else { return }
        
        resources[order.itemId] = owned - order.amount
        if resources[order.itemId] == 0 {
            resources.removeValue(forKey: order.itemId)
        }
        gold += order.rewardGold
        addExp(order.rewardExp)
        orders.remove(at: idx)
        refillOrders()
    }
    
    // MARK: - 工廠加工（例如：2 小麥 -> 1 麵包）
    func craftBread() -> Bool {
        let wheatCount = resources["wheat"] ?? 0
        guard wheatCount >= 2 else { return false }
        resources["wheat"] = wheatCount - 2
        if resources["wheat"] == 0 { resources.removeValue(forKey: "wheat") }
        resources["bread", default: 0] += 1
        addExp(15)
        saveUserData()
        return true
    }
    
    // MARK: - 地圖移動與種植
    func moveMapEntry(id: String, toX newX: Int, toY newY: Int) {
        guard let index = mapEntries.firstIndex(where: { $0.id == id }) else { return }
        let oldX = mapEntries[index].x
        let oldY = mapEntries[index].y
        if oldX == newX && oldY == newY { return }
        
        mapEntries[index].x = newX
        mapEntries[index].y = newY
        
        let oldKey = "\(oldX),\(oldY)"
        let newKey = "\(newX),\(newY)"
        if var plot = plots.removeValue(forKey: oldKey) {
            plot.x = newX
            plot.y = newY
            plots[newKey] = plot
        }
        saveUserData()
    }
    
    func plantCrop(x: Int, y: Int, cropName: String) {
        let total = cropDurations[cropName] ?? 120
        let key = "\(x),\(y)"
        plots[key] = CropPlotState(x: x, y: y, cropName: cropName, elapsed: 0, total: total)
        saveUserData()
    }
    
    func harvestCrop(x: Int, y: Int) {
        let key = "\(x),\(y)"
        guard let plot = plots[key], plot.isReady else { return }
        resources[plot.cropName, default: 0] += 1
        let info = goodsInfo(for: plot.cropName)
        addExp(info.exp)
        plots.removeValue(forKey: key)
        saveUserData()
    }
    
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
