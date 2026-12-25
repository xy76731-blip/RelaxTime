import SwiftUI

struct StorehouseEventView: View {
    let gridCoord: String
    @Binding var gold: Int
    var onClose: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            Text("倉庫 (\(gridCoord))")
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundColor(.brown)
            
            Text("點擊倉庫觸發了 StorehouseEvent.swift！\n未來可以在這裡放物品列表與容量。")
                .multilineTextAlignment(.center)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(.secondary)
            
            HStack(spacing: 14) {
                Button(action: {
                    gold += 50
                }) {
                    Text("測試領取 +50 金幣")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Color.green)
                        .cornerRadius(14)
                }
                
                Button(action: onClose) {
                    Text("關閉")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(Color.orange)
                        .cornerRadius(14)
                }
            }
        }
        .padding(28)
        .background(Color(red: 0.99, green: 0.96, blue: 0.88))
        .cornerRadius(24)
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(Color.brown, lineWidth: 4)
        )
        .shadow(radius: 15)
    }
}
