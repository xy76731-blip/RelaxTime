import SpriteKit
import Combine

class FarmScene: SKScene {
    private let tileW: CGFloat = 200.0
    private let tileH: CGFloat = 120.0
    
    // 建築佔地尺寸對照表
    private let buildingSizes: [String: (w: Int, h: Int)] = [
        "storehouse": (2, 2)
    ]
    
    private let cam = SKCameraNode()
    private let worldNode = SKNode()
    private var tileNodes: [String: SKSpriteNode] = [:]
    private var cropNodes: [String: SKSpriteNode] = [:]
    
    private var mapMinX = 0, mapMaxX = 3
    private var mapMinY = 0, mapMaxY = 3
    private var minCamX: CGFloat = -400, maxCamX: CGFloat = 400
    private var minCamY: CGFloat = -400, maxCamY: CGFloat = 400
    
    // 長按移動狀態
    private var draggingEntryId: String? = nil
    private var cancellables = Set<AnyCancellable>()
    
    var onEventTriggered: ((String, String) -> Void)?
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
        
        rebuildMap()
        cam.position = CGPoint(x: (minCamX + maxCamX) / 2, y: (minCamY + maxCamY) / 2)
        
        // 監聽資料變化（作物成長階段改變時自動更新圖片）
        GameDataManager.shared.$plots
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refreshCropOverlays() }
            .store(in: &cancellables)
        
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        view.addGestureRecognizer(pan)
        
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        view.addGestureRecognizer(pinch)
        
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        view.addGestureRecognizer(tap)
        
        // 長按 0.5 秒進入拖曳移動模式
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.5
        view.addGestureRecognizer(longPress)
    }
    
    private func rebuildMap() {
        worldNode.removeAllChildren()
        tileNodes.removeAll()
        cropNodes.removeAll()
        
        let entries = GameDataManager.shared.mapEntries
        guard !entries.isEmpty else { return }
        
        var foundFirst = false
        for entry in entries {
            let size = buildingSizes[entry.imageName] ?? (1, 1)
            let minX = entry.x, maxX = entry.x + size.w - 1
            let minY = entry.y, maxY = entry.y + size.h - 1
            
            if !foundFirst {
                mapMinX = minX; mapMaxX = maxX; mapMinY = minY; mapMaxY = maxY
                foundFirst = true
            } else {
                mapMinX = min(mapMinX, minX); mapMaxX = max(mapMaxX, maxX)
                mapMinY = min(mapMinY, minY); mapMaxY = max(mapMaxY, maxY)
            }
            
            let centerX = CGFloat(minX + maxX) / 2.0
            let centerY = CGFloat(minY + maxY) / 2.0
            let pos = gridToIso(x: centerX, y: centerY)
            let scale = CGFloat(max(size.w, size.h))
            let drawSize = CGSize(width: tileW * scale, height: tileH * scale)
            
            let sprite: SKSpriteNode
            if let tex = getTexture(named: entry.imageName) {
                sprite = SKSpriteNode(texture: tex, size: drawSize)
            } else {
                sprite = SKSpriteNode(color: .systemPink.withAlphaComponent(0.6), size: drawSize)
            }
            sprite.position = pos
            sprite.zPosition = CGFloat(maxX + maxY)
            sprite.name = entry.id
            worldNode.addChild(sprite)
            tileNodes[entry.id] = sprite
        }
        
        let pTop = gridToIso(x: CGFloat(mapMinX), y: CGFloat(mapMinY))
        let pBottom = gridToIso(x: CGFloat(mapMaxX), y: CGFloat(mapMaxY))
        let pLeft = gridToIso(x: CGFloat(mapMinX), y: CGFloat(mapMaxY))
        let pRight = gridToIso(x: CGFloat(mapMaxX), y: CGFloat(mapMinY))
        
        let pad: CGFloat = 200
        minCamX = pLeft.x - pad; maxCamX = pRight.x + pad
        minCamY = pBottom.y - pad; maxCamY = pTop.y + pad
        
        refreshCropOverlays()
    }
    
    // 更新所有土地上的 4 階段作物圖片（200x120）
    private func refreshCropOverlays() {
        for (_, node) in cropNodes { node.removeFromParent() }
        cropNodes.removeAll()
        
        let plots = GameDataManager.shared.plots
        for (key, plot) in plots {
            let pos = gridToIso(x: CGFloat(plot.x), y: CGFloat(plot.y))
            let size = CGSize(width: tileW, height: tileH)
            
            let cropSprite: SKSpriteNode
            if let tex = getTexture(named: plot.stageImageName) {
                cropSprite = SKSpriteNode(texture: tex, size: size)
            } else {
                // 尚未補上階段圖片時的淡綠色小圓點提醒
                cropSprite = SKSpriteNode(color: plot.isReady ? .orange.withAlphaComponent(0.75) : .green.withAlphaComponent(0.55), size: CGSize(width: 48, height: 28))
            }
            cropSprite.position = pos
            cropSprite.zPosition = CGFloat(plot.x + plot.y) + 0.5
            worldNode.addChild(cropSprite)
            cropNodes[key] = cropSprite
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
        CGPoint(x: (x - y) * (tileW / 2.0), y: -(x + y) * (tileH / 2.0))
    }
    
    private func isoToGrid(pos: CGPoint) -> (Int, Int) {
        let x = (pos.x / (tileW / 2.0) - pos.y / (tileH / 2.0)) / 2.0
        let y = (-pos.y / (tileH / 2.0) - pos.x / (tileW / 2.0)) / 2.0
        return (Int(round(x)), Int(round(y)))
    }
    
    private func findEntry(at gx: Int, gy: Int) -> SavedMapEntry? {
        return GameDataManager.shared.mapEntries.reversed().first { entry in
            let size = buildingSizes[entry.imageName] ?? (1, 1)
            return gx >= entry.x && gx <= entry.x + size.w - 1 &&
                   gy >= entry.y && gy <= entry.y + size.h - 1
        }
    }
    
    // MARK: - 手勢操作
    @objc private func handlePan(_ sender: UIPanGestureRecognizer) {
        guard draggingEntryId == nil, let view = self.view else { return }
        let translation = sender.translation(in: view)
        let newX = cam.position.x - translation.x * cam.xScale
        let newY = cam.position.y + translation.y * cam.yScale
        cam.position.x = min(max(newX, minCamX), maxCamX)
        cam.position.y = min(max(newY, minCamY), maxCamY)
        sender.setTranslation(.zero, in: view)
    }
    
    @objc private func handlePinch(_ sender: UIPinchGestureRecognizer) {
        if sender.state == .changed {
            let newScale = cam.xScale / sender.scale
            cam.setScale(min(max(newScale, 0.25), 2.5))
            sender.scale = 1.0
        }
    }
    
    @objc private func handleTap(_ sender: UITapGestureRecognizer) {
        guard draggingEntryId == nil else { return }
        let scenePoint = convertPoint(fromView: sender.location(in: self.view))
        let (gx, gy) = isoToGrid(pos: scenePoint)
        
        if let hit = findEntry(at: gx, gy: gy), hit.eventName != "0" {
            onEventTriggered?(hit.eventName, "\(hit.x),\(hit.y)")
        }
    }
    
    @objc private func handleLongPress(_ sender: UILongPressGestureRecognizer) {
        let scenePoint = convertPoint(fromView: sender.location(in: self.view))
        let (gx, gy) = isoToGrid(pos: scenePoint)
        
        switch sender.state {
        case .began:
            if let hit = findEntry(at: gx, gy: gy), hit.imageName != "grass" {
                draggingEntryId = hit.id
                if let node = tileNodes[hit.id] {
                    node.alpha = 0.75
                    node.setScale(1.08)
                    node.zPosition = 999
                }
            }
        case .changed:
            if let id = draggingEntryId, let node = tileNodes[id] {
                node.position = scenePoint
            }
        case .ended, .cancelled:
            if let id = draggingEntryId {
                GameDataManager.shared.moveMapEntry(id: id, toX: gx, toY: gy)
                draggingEntryId = nil
                rebuildMap()
            }
        default:
            break
        }
    }
}
