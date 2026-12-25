import SpriteKit

class FarmScene: SKScene {
    // 菱形草坪尺寸（完全對應你的 200x120 像素規格）
    private let tileW: CGFloat = 200.0
    private let tileH: CGFloat = 120.0
    
    // 區塊設定：每個區塊 16x16 格，只保留周圍半徑 1（共 3x3 = 9 個區塊）
    private let chunkSize: Int = 16
    private let activeRadius: Int = 1
    
    private let cam = SKCameraNode()
    private let worldNode = SKNode()
    private let grassTexture = SKTexture(imageNamed: "grass")
    
    // 已載入的區塊紀錄（關閉 App 後自動清空，下次從 (0,0) 開始）
    private var loadedChunks: [ChunkCoord: SKNode] = [:]
    private var lastCenterChunk: ChunkCoord?
    
    struct ChunkCoord: Hashable {
        let cx: Int
        let cy: Int
    }
    
    static func makeScene() -> FarmScene {
        let scene = FarmScene(size: CGSize(width: 1280, height: 800))
        scene.scaleMode = .aspectFill
        return scene
    }
    
    override func didMove(to view: SKView) {
        backgroundColor = SKColor(red: 0.68, green: 0.85, blue: 0.92, alpha: 1.0)
        addChild(worldNode)
        
        camera = cam
        addChild(cam)
        cam.position = .zero
        
        // 支援拖曳與縮放
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        view.addGestureRecognizer(pan)
        
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        view.addGestureRecognizer(pinch)
        
        updateChunks()
    }
    
    // 網格座標 (x, y) 轉換為螢幕像素座標
    private func gridToIso(x: Int, y: Int) -> CGPoint {
        let px = CGFloat(x - y) * (tileW / 2.0)
        let py = CGFloat(-(x + y)) * (tileH / 2.0)
        return CGPoint(x: px, y: py)
    }
    
    // 螢幕像素座標反推網格座標 (x, y)
    private func isoToGrid(pos: CGPoint) -> (Int, Int) {
        let x = (pos.x / (tileW / 2.0) - pos.y / (tileH / 2.0)) / 2.0
        let y = (-pos.y / (tileH / 2.0) - pos.x / (tileW / 2.0)) / 2.0
        return (Int(round(x)), Int(round(y)))
    }
    
    // 動態區塊載入與記憶體釋放
    private func updateChunks() {
        let (gx, gy) = isoToGrid(pos: cam.position)
        let centerChunk = ChunkCoord(
            cx: Int(floor(Double(gx) / Double(chunkSize))),
            cy: Int(floor(Double(gy) / Double(chunkSize)))
        )
        
        if centerChunk == lastCenterChunk { return }
        lastCenterChunk = centerChunk
        
        var needed = Set<ChunkCoord>()
        for dx in -activeRadius...activeRadius {
            for dy in -activeRadius...activeRadius {
                needed.insert(ChunkCoord(cx: centerChunk.cx + dx, cy: centerChunk.cy + dy))
            }
        }
        
        // 1. 卸載並刪除離開範圍的區塊（釋放記憶體）
        for (coord, node) in loadedChunks where !needed.contains(coord) {
            node.removeFromParent()
            loadedChunks.removeValue(forKey: coord)
        }
        
        // 2. 載入新進入範圍的區塊
        for coord in needed where loadedChunks[coord] == nil {
            let chunkNode = buildChunk(coord: coord)
            worldNode.addChild(chunkNode)
            loadedChunks[coord] = chunkNode
        }
    }
    
    private func buildChunk(coord: ChunkCoord) -> SKNode {
        let node = SKNode()
        let startX = coord.cx * chunkSize
        let startY = coord.cy * chunkSize
        
        for localX in 0..<chunkSize {
            for localY in 0..<chunkSize {
                let gx = startX + localX
                let gy = startY + localY
                let pos = gridToIso(x: gx, y: gy)
                
                let tile = SKSpriteNode(texture: grassTexture, size: CGSize(width: tileW, height: tileH))
                tile.position = pos
                tile.zPosition = CGFloat(gx + gy)
                node.addChild(tile)
                
                // 測試用：在每塊草坪中央顯示 (x, y) 座標
                let label = SKLabelNode(text: "\(gx),\(gy)")
                label.fontSize = 18
                label.fontName = "Helvetica-Bold"
                label.fontColor = .white
                label.verticalAlignmentMode = .center
                label.position = CGPoint(x: 0, y: 0)
                label.zPosition = 1
                tile.addChild(label)
            }
        }
        return node
    }
    
    // MARK: - 觸控手勢
    @objc private func handlePan(_ sender: UIPanGestureRecognizer) {
        guard let view = self.view else { return }
        let translation = sender.translation(in: view)
        cam.position.x -= translation.x * cam.xScale
        cam.position.y += translation.y * cam.yScale
        sender.setTranslation(.zero, in: view)
        updateChunks()
    }
    
    @objc private func handlePinch(_ sender: UIPinchGestureRecognizer) {
        if sender.state == .changed {
            let newScale = cam.xScale / sender.scale
            cam.setScale(min(max(newScale, 0.5), 3.0))
            sender.scale = 1.0
        }
    }
}
