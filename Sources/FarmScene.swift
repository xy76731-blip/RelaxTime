import SpriteKit

// 地圖單筆資料結構
struct MapTileEntry {
    let x: Int
    let y: Int
    let imageName: String
    let minX: Int
    let maxX: Int
    let minY: Int
    let maxY: Int
    let eventName: String // "0" 代表不觸發事件
    
    var spanX: Int { maxX - minX + 1 }
    var spanY: Int { maxY - minY + 1 }
    
    func contains(gx: Int, gy: Int) -> Bool {
        return gx >= minX && gx <= maxX && gy >= minY && gy <= maxY
    }
}

class FarmScene: SKScene {
    // 基準菱形草坪尺寸
    private let tileW: CGFloat = 200.0
    private let tileH: CGFloat = 120.0
    
    // 建築佔地尺寸對照表：(寬格數, 高格數)，未列出的預設為 (1, 1)
    private let buildingSizes: [String: (w: Int, h: Int)] = [
        "storehouse": (2, 2),
        // 未來有新的大建築，直接加在這裡即可，例如：
        // "windmill": (2, 2),
        // "house": (3, 2)
    ]
    
    private let cam = SKCameraNode()
    private let worldNode = SKNode()
    
    private var mapEntries: [MapTileEntry] = []
    private var mapMinX = 0, mapMaxX = 3
    private var mapMinY = 0, mapMaxY = 3
    
    // 鏡頭移動邊界（像素）
    private var minCamX: CGFloat = -400
    private var maxCamX: CGFloat = 400
    private var minCamY: CGFloat = -400
    private var maxCamY: CGFloat = 400
    
    // 事件觸發回呼（API 給 ContentView 接）
    var onEventTriggered: ((String, String) -> Void)?
    
    // 圖片快取，避免重複讀檔
    private var textureCache: [String: SKTexture] = [:]
    
    static func makeScene(onEvent: @escaping (String, String) -> Void) -> FarmScene {
        let scene = FarmScene(size: CGSize(width: 1280, height: 800))
        scene.scaleMode = .aspectFill
        scene.onEventTriggered = onEvent
        return scene
    }
    
    override func didMove(to view: SKView) {
        backgroundColor = SKColor(red: 0.68, green: 0.85, blue: 0.92, alpha: 1.0)
        addChild(worldNode)
        
        camera = cam
        addChild(cam)
        
        loadMapDatabase()
        buildFixedMap()
        
        // 初始鏡頭對準地圖正中心
        cam.position = CGPoint(x: (minCamX + maxCamX) / 2, y: (minCamY + maxCamY) / 2)
        
        // 手勢：拖曳移動、雙指縮放、點擊觸發
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        view.addGestureRecognizer(pan)
        
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        view.addGestureRecognizer(pinch)
        
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        view.addGestureRecognizer(tap)
    }
    
    // 讀取簡化版 Assets/map_data.txt
    private func loadMapDatabase() {
        mapEntries.removeAll()
        guard let path = Bundle.main.path(forResource: "map_data", ofType: "txt"),
              let content = try? String(contentsOfFile: path, encoding: .utf8) else {
            return
        }
        
        var foundFirst = false
        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("#") { continue }
            
            let parts = line.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            guard parts.count >= 4,
                  let x = Int(parts[0]),
                  let y = Int(parts[1]) else { continue }
            
            let imageName = parts[2]
            let eventName = parts[3]
            
            // 自動查詢該圖片佔幾格（找不到就預設 1x1）
            let size = buildingSizes[imageName] ?? (1, 1)
            let minX = x
            let maxX = x + size.w - 1
            let minY = y
            let maxY = y + size.h - 1
            
            let entry = MapTileEntry(
                x: x, y: y,
                imageName: imageName,
                minX: minX, maxX: maxX,
                minY: minY, maxY: maxY,
                eventName: eventName
            )
            mapEntries.append(entry)
            
            if !foundFirst {
                mapMinX = minX; mapMaxX = maxX
                mapMinY = minY; mapMaxY = maxY
                foundFirst = true
            } else {
                mapMinX = min(mapMinX, minX)
                mapMaxX = max(mapMaxX, maxX)
                mapMinY = min(mapMinY, minY)
                mapMaxY = max(mapMaxY, maxY)
            }
        }
        
        // 計算固定地圖的攝影機可移動像素範圍（外加一小圈緩衝）
        let pTop = gridToIso(x: CGFloat(mapMinX), y: CGFloat(mapMinY))
        let pBottom = gridToIso(x: CGFloat(mapMaxX), y: CGFloat(mapMaxY))
        let pLeft = gridToIso(x: CGFloat(mapMinX), y: CGFloat(mapMaxY))
        let pRight = gridToIso(x: CGFloat(mapMaxX), y: CGFloat(mapMinY))
        
        let pad: CGFloat = 150
        minCamX = pLeft.x - pad
        maxCamX = pRight.x + pad
        minCamY = pBottom.y - pad
        maxCamY = pTop.y + pad
    }
    
    // 依據資料庫建立固定地圖
    private func buildFixedMap() {
        worldNode.removeAllChildren()
        
        for entry in mapEntries {
            // 取得佔地中心點座標
            let centerX = CGFloat(entry.minX + entry.maxX) / 2.0
            let centerY = CGFloat(entry.minY + entry.maxY) / 2.0
            let pos = gridToIso(x: centerX, y: centerY)
            
            // 多格佔地自動放大（例如 2x2 的 storehouse 寬高就是 2 倍）
            let scale = CGFloat(max(entry.spanX, entry.spanY))
            let drawSize = CGSize(width: tileW * scale, height: tileH * scale)
            
            let sprite: SKSpriteNode
            if let tex = getTexture(named: entry.imageName) {
                sprite = SKSpriteNode(texture: tex, size: drawSize)
            } else {
                // 找不到圖片時的占位方塊，方便除錯
                sprite = SKSpriteNode(color: .systemPink.withAlphaComponent(0.6), size: drawSize)
            }
            
            sprite.position = pos
            sprite.zPosition = CGFloat(entry.maxX + entry.maxY)
            worldNode.addChild(sprite)
            
            // 座標標示文字（測試用）
            let label = SKLabelNode(text: "\(entry.x),\(entry.y)")
            label.fontSize = 18
            label.fontName = "Helvetica-Bold"
            label.fontColor = .white
            label.verticalAlignmentMode = .center
            label.zPosition = 1
            sprite.addChild(label)
        }
    }
    
    private func getTexture(named name: String) -> SKTexture? {
        if let cached = textureCache[name] { return cached }
        guard let path = Bundle.main.path(forResource: name, ofType: "png"),
              let uiImg = UIImage(contentsOfFile: path) else { return nil }
        let tex = SKTexture(image: uiImg)
        textureCache[name] = tex
        return tex
    }
    
    private func gridToIso(x: CGFloat, y: CGFloat) -> CGPoint {
        let px = (x - y) * (tileW / 2.0)
        let py = -(x + y) * (tileH / 2.0)
        return CGPoint(x: px, y: py)
    }
    
    private func isoToGrid(pos: CGPoint) -> (Int, Int) {
        let x = (pos.x / (tileW / 2.0) - pos.y / (tileH / 2.0)) / 2.0
        let y = (-pos.y / (tileH / 2.0) - pos.x / (tileW / 2.0)) / 2.0
        return (Int(round(x)), Int(round(y)))
    }
    
    // MARK: - 觸控與邊界限制
    @objc private func handlePan(_ sender: UIPanGestureRecognizer) {
        guard let view = self.view else { return }
        let translation = sender.translation(in: view)
        let newX = cam.position.x - translation.x * cam.xScale
        let newY = cam.position.y + translation.y * cam.yScale
        
        // 限制鏡頭不可超出固定地圖邊界
        cam.position.x = min(max(newX, minCamX), maxCamX)
        cam.position.y = min(max(newY, minCamY), maxCamY)
        sender.setTranslation(.zero, in: view)
    }
    
    @objc private func handlePinch(_ sender: UIPinchGestureRecognizer) {
        if sender.state == .changed {
            let newScale = cam.xScale / sender.scale
            // 提高最大放大倍率：0.25 代表最高放大 4 倍，2.5 代表最遠縮小
            cam.setScale(min(max(newScale, 0.25), 2.5))
            sender.scale = 1.0
        }
    }
    
    @objc private func handleTap(_ sender: UITapGestureRecognizer) {
        let viewPoint = sender.location(in: self.view)
        let scenePoint = convertPoint(fromView: viewPoint)
        let (gx, gy) = isoToGrid(pos: scenePoint)
        
        // 由最上層往回找，找到第一個包含 (gx, gy) 且有事件的項目
        if let hit = mapEntries.reversed().first(where: { $0.contains(gx: gx, gy: gy) && $0.eventName != "0" }) {
            onEventTriggered?(hit.eventName, "\(gx),\(gy)")
        }
    }
}
