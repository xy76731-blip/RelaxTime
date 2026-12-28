import SwiftUI

struct FactoryEventView: View {
    let gridCoord: String
    @ObservedObject var dataManager = GameDataManager.shared
    @State private var statusMessage: String = ""
    var onClose: () -> Void
    
    var body: some View {
        let wheatCount = dataManager.resources["wheat"] ?? 0
        let canCraft = wheatCount >= 2
        
        VStack(spacing: 16) {
            Text("烘焙工廠 (\(gridCoord))")
                .font(.system(size: 26, weight: .black, design: .rounded))
                .foregroundColor(.brown)
            
            VStack(spacing: 10) {
                Text("配方：小麥 ×2 ➔ 麵包 ×1")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundColor(.primary)
                
                Text("目前小麥：\(wheatCount) ｜ 價值：35 金幣 ｜ 經驗 +15")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
                
                Button(action: {
                    if dataManager.craftBread() {
                        statusMessage = "成功製作 1 個麵包！"
                    } else {
                        statusMessage = "小麥不足（需要 2 個）"
                    }
                }) {
                    Text("製作麵包")
                        .font(.system(size: 18, weight: .black))
                        .foregroundColor(.white)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 12)
                        .background(canCraft ? Color.orange : Color.gray)
                        .cornerRadius(14)
                }
                .disabled(!canCraft)
                
                if !statusMessage.isEmpty {
                    Text(statusMessage)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.green)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.9))
            .cornerRadius(16)
            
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
        .frame(maxWidth: 380)
        .background(Color(red: 0.99, green: 0.96, blue: 0.88))
        .cornerRadius(24)
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.brown, lineWidth: 4))
        .shadow(radius: 15)
    }
}
