import SwiftUI

struct StorehouseEventView: View {
    let gridCoord: String
    @ObservedObject var dataManager = GameDataManager.shared
    var onClose: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            Text("倉庫資源 (\(gridCoord))")
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundColor(.brown)
            
            if dataManager.resources.isEmpty {
                Text("倉庫目前是空的\n快去土地種植並收成作物吧！")
                    .multilineTextAlignment(.center)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(.secondary)
                    .padding(.vertical, 14)
            } else {
                VStack(spacing: 10) {
                    ForEach(dataManager.resources.keys.sorted(), id: \.self) { name in
                        HStack(spacing: 12) {
                            // 直接讀取倉庫圖示：{作物}.png（例如 grass.png、wheat.png）
                            if let path = Bundle.main.path(forResource: name, ofType: "png"),
                               let uiImg = UIImage(contentsOfFile: path) {
                                Image(uiImage: uiImg)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 44, height: 44)
                            }
                            
                            Text(GameDataManager.chineseName(for: name))
                                .font(.system(size: 21, weight: .bold))
                                .foregroundColor(.primary)
                            Spacer()
                            Text("x \(dataManager.resources[name] ?? 0)")
                                .font(.system(size: 21, weight: .black, design: .rounded))
                                .foregroundColor(.orange)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.85))
                        .cornerRadius(12)
                    }
                }
            }
            
            HStack(spacing: 14) {
                Button(action: {
                    dataManager.addGold(50)
                }) {
                    Text("測試 +50 金幣")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.green)
                        .cornerRadius(14)
                }
                
                Button(action: onClose) {
                    Text("關閉")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .background(Color.orange)
                        .cornerRadius(14)
                }
            }
        }
        .padding(26)
        .frame(maxWidth: 380)
        .background(Color(red: 0.99, green: 0.96, blue: 0.88))
        .cornerRadius(24)
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.brown, lineWidth: 4))
        .shadow(radius: 15)
    }
}
