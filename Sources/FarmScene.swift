import SpriteKit
import Combine

class FarmScene: SKScene {
    private let tileW: CGFloat = 200.0
    private let tileH: CGFloat = 120.0
    
    private let buildingSizes: [String: (w: Int, h: Int)] = [
        "storehouse": (2, 2)
    ]
    
    private let cam = SKCameraNode()
    private let worldNode = SKNode()
    private var tileNodes: [String: SKSpriteNode] = [:]
    private var cropNodes: [String: SKSpriteNode] = [:]
    
    // 懸浮在土地正上方的迷你進度條氣泡
    private var floatingPopupNode: SKNode? = nil
    private var selectedPlotCoord: String? = nil
    
    private var mapMinX = 0, mapMaxX = 3
    private var mapMinY = 0, mapMaxY = 3
    private var minCamX: CGFloat = -400, maxCamX: CGFloat = 400
    private var minCamY: CGFloat = -400, maxCamY: CGFloat = 400
    
    // 手勢狀態
    private var draggingEntryId: String? = nil
    private var isBatchHarvesting = false
    private var cancellables = Set<AnyCancellable>()
    
    // 供外部 SwiftUI 通知目前正在「批量種植」的作物名稱（nil = 未開啟）
    var activePlantCrop: String? = nil
    
    var onEventTriggered: ((String, String) -> Void)?
    var onEmptyLandTapped: ((Int, Int) -> Void)?
    var onDismissFloatingUI: (() -> Void)?
    
    private var textureCache: [String: SKTexture] = [:]
    
    static func makeScene(
        onEvent: @escaping (String, String) -> Void,
        onEmptyLandTapped: @escaping (Int, Int) -> Void,
        onDismissFloatingUI: @escaping () -> Void
    ) -> FarmScene {
        let scene = FarmScene(size: CGSize(width: 1280, height: 800))
        scene.scaleMode = .aspectFill
        scene.onEventTriggered = onEvent
        scene.onEmptyLandTapped = onEmptyLandTapped
        scene.onDismissFloatingUI = onDismissFloatingUI
        return scene
    }
    
    override func didMove(to view: SKView) {
        backgroundColor = SKColor(red: 0.68, green: 0.85, blue: 0.92, alpha: 1.0)
        addChild(worldNode)
        camera = cam
        addChild(cam)
        
        rebuildMap()
        cam.position = CGPoint(x: (minCamX + maxCamX) / 2, y: (minCamY + maxCamY) / 2)
        
        // 每秒更新作物階段圖片與懸浮進度條
        GameDataManager.shared.$tick
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.refreshCropOverlays()
                self?.updateFloatingProgressPopup()
            }
            .store(in: &cancellables)
        
        GameDataManager.shared.$plots
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.refreshCropOverlays()
                self?.updateFloatingProgressPopup()
            }
            .store(in: &cancellables)
        
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        view.addGestureRecognizer(pan)
        
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        view.addGestureRecognizer(pinch)
        
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        view.addGestureRecognizer(tap)
        
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.5
        view.addGestureRecognizer(longPress)
    }
    
    private func rebuildMap() {
        worldNode.removeAllChildren()
        tileNodes.removeAll()
        cropNodes.removeAll()
        floatingPopupNode = nil
        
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
        }
        
        // 底層鋪滿 grass.png
        let grassTex = getTexture(named: "grass")
        for gx in mapMinX...mapMaxX {
            for gy in mapMinY...mapMaxY {
                let pos = gridToIso(x: CGFloat(gx), y: CGFloat(gy))
                let bgTile: SKSpriteNode
                if let tex = grassTex {
                    bgTile = SKSpriteNode(texture: tex, size: CGSize(width: tileW, height: tileH))
                } else {
                    bgTile = SKSpriteNode(color: SKColor(red: 0.48, green: 0.78, blue: 0.34, alpha: 1.0), size: CGSize(width: tileW, height: tileH))
                }
                bgTile.position = pos
                bgTile.zPosition = -100 + CGFloat(gx + gy) * 0.01
                worldNode.addChild(bgTile)
            }
        }
        
        // 上層建築與土地
        for entry in entries {
            if entry.imageName == "grass" { continue }
            
            let size = buildingSizes[entry.imageName] ?? (1, 1)
            let minX = entry.x, maxX = entry.x + size.w - 1
            let minY = entry.y, maxY = entry.y + size.h - 1
            let centerX = CGFloat(minX + maxX) / 2.0
            let centerY = CGFloat(minY + maxY) / 2.0
            let pos = gridToIso(x: centerX, y: centerY)
            let scale = CGFloat(max(size.w, size.h))
            let drawSize = CGSize(width: tileW * scale, height: tileH * scale)
            
            let sprite: SKSpriteNode
            if let tex = getTexture(named: entry.imageName) {
                sprite = SKSpriteNode(texture: tex, size: drawSize)
            } else {
                sprite = SKSpriteNode(color: .systemOrange.withAlphaComponent(0.75), size: CGSize(width: tileW * 0.8, height: tileH * 0.8))
                let label = SKLabelNode(text: entry.imageName)
                label.fontSize = 20
                label.fontName = "Helvetica-Bold"
                label.fontColor = .white
                label.verticalAlignmentMode = .center
                sprite.addChild(label)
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
                cropSprite = SKSpriteNode(color: plot.isReady ? .orange.withAlphaComponent(0.75) : .green.withAlphaComponent(0.55), size: CGSize(width: 48, height: 28))
            }
            cropSprite.position = pos
            cropSprite.zPosition = CGFloat(plot.x + plot.y) + 0.5
            worldNode.addChild(cropSprite)
            cropNodes[key] = cropSprite
        }
    }
    
    // 在土地正上方顯示《卡通農場》式懸浮迷你進度條
    private func showFloatingProgressPopup(for coord: String) {
        selectedPlotCoord = coord
        updateFloatingProgressPopup()
    }
    
    private func hideFloatingProgressPopup() {
        selectedPlotCoord = nil
        floatingPopupNode?.removeFromParent()
        floatingPopupNode = nil
    }
    
    private func updateFloatingProgressPopup() {
        guard let coord = selectedPlotCoord,
              let plot = GameDataManager.shared.plots[coord] else {
            floatingPopupNode?.removeFromParent()
            floatingPopupNode = nil
            return
        }
        
        floatingPopupNode?.removeFromParent()
        
        let container = SKNode()
        let pos = gridToIso(x: CGFloat(plot.x), y: CGFloat(plot.y))
        container.position = CGPoint(x: pos.x, y: pos.y + 85)
        container.zPosition = 2000
        
        let bg = SKShapeNode(rectOf: CGSize(width: 170, height: 58), cornerRadius: 12)
        bg.fillColor = SKColor(red: 0.99, green: 0.96, blue: 0.88, alpha: 0.96)
        bg.strokeColor = .brown
        bg.lineWidth = 3
        container.addChild(bg)
        
        let cnName = GameDataManager.chineseName(for: plot.cropName)
        let titleText = plot.isReady ? "\(cnName) 已成熟！" : "\(cnName) \(GameDataManager.formatTime(seconds: plot.remaining))"
        let label = SKLabelNode(text: titleText)
        label.fontName = "Helvetica-Bold"
        label.fontSize = 15
        label.fontColor = plot.isReady ? .orange : .brown
        label.position = CGPoint(x: 0, y: 8)
        container.addChild(label)
        
        // 進度條背景
        let barWidth: CGFloat = 140
        let barHeight: CGFloat = 12
        let barBg = SKShapeNode(rectOf: CGSize(width: barWidth, height: barHeight), cornerRadius: 6)
        barBg.fillColor = SKColor.black.withAlphaComponent(0.18)
        barBg.strokeColor = .clear
        barBg.position = CGPoint(x: 0, y: -12)
        container.addChild(barBg)
        
        // 進度條填充
        let ratio = min(1.0, max(0.0, CGFloat(plot.elapsed) / CGFloat(max(1, plot.total))))
        let fillWidth = max(6, barWidth * ratio)
        let barFill = SKShapeNode(rectOf: CGSize(width: fillWidth, height: barHeight), cornerRadius: 6)
        barFill.fillColor = plot.isReady ? .orange : SKColor(red: 0.35, green: 0.78, blue: 0.25, alpha: 1.0)
        barFill.strokeColor = .clear
        barFill.position = CGPoint(x: -barWidth / 2 + fillWidth / 2, y: -12)
        container.addChild(barFill)
        
        worldNode.addChild(container)
        floatingPopupNode = container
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
    
    // MARK: - 手勢操作（含批量種植/收割與懸浮進度條自動隱藏）
    @objc private func handlePan(_ sender: UIPanGestureRecognizer) {
        guard draggingEntryId == nil, let view = self.view else { return }
        let scenePoint = convertPoint(fromView: sender.location(in: view))
        let (gx, gy) = isoToGrid(pos: scenePoint)
        
        if sender.state == .began {
            // 滑動時自動隱藏懸浮進度條
            hideFloatingProgressPopup()
            
            // 如果目前有選取要「批量種植」的作物，直接進入批量種植模式
            if let crop = activePlantCrop, let hit = findEntry(at: gx, gy: gy), hit.imageName == "land" {
                GameDataManager.shared.plantCrop(x: hit.x, y: hit.y, cropName: crop)
                return
            }
            
            // 如果起點是「已成熟」的土地，直接進入批量收割模式
            let key = "\(gx),\(gy)"
            if let plot = GameDataManager.shared.plots[key], plot.isReady {
                isBatchHarvesting = true
                GameDataManager.shared.harvestCrop(x: gx, y: gy)
                return
            }
            
            // 一般滑動地圖時，也把底部的種子選擇條收起來
            onDismissFloatingUI?()
        } else if sender.state == .changed {
            // 批量種植中
            if let crop = activePlantCrop {
                if let hit = findEntry(at: gx, gy: gy), hit.imageName == "land" {
                    GameDataManager.shared.plantCrop(x: hit.x, y: hit.y, cropName: crop)
                }
                return
            }
            // 批量收割中
            if isBatchHarvesting {
                GameDataManager.shared.harvestCrop(x: gx, y: gy)
                return
            }
            // 一般拖曳鏡頭
            let translation = sender.translation(in: view)
            let newX = cam.position.x - translation.x * cam.xScale
            let newY = cam.position.y + translation.y * cam.yScale
            cam.position.x = min(max(newX, minCamX), maxCamX)
            cam.position.y = min(max(newY, minCamY), maxCamY)
            sender.setTranslation(.zero, in: view)
        } else if sender.state == .ended || sender.state == .cancelled {
            isBatchHarvesting = false
        }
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
        
        guard let hit = findEntry(at: gx, gy: gy) else {
            hideFloatingProgressPopup()
            onDismissFloatingUI?()
            return
        }
        
        // 點擊的是土地（不跳全螢幕彈窗！）
        if hit.imageName == "land" {
            let key = "\(hit.x),\(hit.y)"
            if let plot = GameDataManager.shared.plots[key] {
                if plot.isReady {
                    // 已成熟：點一下直接收割
                    GameDataManager.shared.harvestCrop(x: hit.x, y: hit.y)
                    hideFloatingProgressPopup()
                } else {
                    // 成長中：在土地正上方懸浮顯示迷你進度條
                    onDismissFloatingUI?()
                    showFloatingProgressPopup(for: key)
                }
            } else {
                // 空地：如果已選好批量種子就直接種下，否則顯示底部種子列
                hideFloatingProgressPopup()
                if let crop = activePlantCrop {
                    GameDataManager.shared.plantCrop(x: hit.x, y: hit.y, cropName: crop)
                } else {
                    onEmptyLandTapped?(hit.x, hit.y)
                }
            }
            return
        }
        
        // 點擊倉庫、訂單看板、工廠等建築
        hideFloatingProgressPopup()
        onDismissFloatingUI?()
        if hit.eventName != "0" {
            onEventTriggered?(hit.eventName, "\(hit.x),\(hit.y)")
        }
    }
    
    @objc private func handleLongPress(_ sender: UILongPressGestureRecognizer) {
        let scenePoint = convertPoint(fromView: sender.location(in: self.view))
        let (gx, gy) = isoToGrid(pos: scenePoint)
        
        switch sender.state {
        case .began:
            hideFloatingProgressPopup()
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
