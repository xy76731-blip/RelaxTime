import SwiftUI

struct StorehouseEventView: View {
    let gridCoord: String
    @ObservedObject var dataManager = GameDataManager.shared
    @State private var selectedItemId: String? = nil
    var onClose: () -> Void
    
    private let columns = [
        GridItem(.adaptive(minimum: 110), spacing: 12)
    ]
    
    var body: some View {
        VStack(spacing: 14) {
            Text("倉庫資源 (\(gridCoord))")
                .font(.system(size: 26, weight: .black, design: .rounded))
                .foregroundColor(.brown)
            
            if dataManager.resources.isEmpty {
                Text("倉庫目前是空的\n快去土地種植並收成作物吧！")
                    .multilineTextAlignment(.center)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.secondary)
                    .padding(.vertical, 20)
            } else {
                // 網格顯示：圖片 | 數量
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(dataManager.resources.keys.sorted(), id: \.self) { name in
                            let count = dataManager.resources[name] ?? 0
                            let isSelected = (selectedItemId == name)
                            
                            Button(action: {
                                selectedItemId = name
                            }) {
                                HStack(spacing: 8) {
                                    if let path = Bundle.main.path(forResource: name, ofType: "png"),
                                       let uiImg = UIImage(contentsOfFile: path) {
                                        Image(uiImage: uiImg)
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: 40, height: 40)
                                    } else {
                                        Image(systemName: "leaf.fill")
                                            .font(.system(size: 26))
                                            .foregroundColor(.green)
                                            .frame(width: 40, height: 40)
                                    }
                                    
                                    Divider().frame(height: 28)
                                    
                                    Text("\(count)")
                                        .font(.system(size: 20, weight: .black, design: .rounded))
                                        .foregroundColor(.orange)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity)
                                .background(isSelected ? Color.yellow.opacity(0.35) : Color.white.opacity(0.9))
                                .cornerRadius(12)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(isSelected ? Color.orange : Color.brown.opacity(0.3), lineWidth: isSelected ? 3 : 1)
                                )
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                }
                .frame(maxHeight: 200)
                
                // 點擊圖示後顯示：(這是小麥) <賣出>
                if let itemId = selectedItemId, let count = dataManager.resources[itemId], count > 0 {
                    let info = dataManager.goodsInfo(for: itemId)
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("(\(info.description))")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.primary)
                            Text("單價：\(info.price) 金幣 ｜ 經驗 +\(info.exp)")
                                .font(.system(size: 13))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Button(action: {
                            dataManager.sellItem(id: itemId, count: 1)
                            if (dataManager.resources[itemId] ?? 0) == 0 {
                                selectedItemId = nil
                            }
                        }) {
                            Text("賣出")
                                .font(.system(size: 16, weight: .black))
                                .foregroundColor(.white)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 10)
                                .background(Color.orange)
                                .cornerRadius(12)
                        }
                    }
                    .padding(12)
                    .background(Color.white.opacity(0.85))
                    .cornerRadius(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.brown.opacity(0.5), lineWidth: 2))
                }
            }
            
            Button(action: onClose) {
                Text("關閉")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 10)
                    .background(Color.gray)
                    .cornerRadius(14)
            }
        }
        .padding(24)
        .frame(maxWidth: 460)
        .background(Color(red: 0.99, green: 0.96, blue: 0.88))
        .cornerRadius(24)
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.brown, lineWidth: 4))
        .shadow(radius: 15)
    }
}
