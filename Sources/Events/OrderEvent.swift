import SwiftUI

struct OrderEventView: View {
    let gridCoord: String
    @ObservedObject var dataManager = GameDataManager.shared
    var onClose: () -> Void
    
    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]
    
    var body: some View {
        VStack(spacing: 14) {
            Text("訂單看板（九宮格）")
                .font(.system(size: 26, weight: .black, design: .rounded))
                .foregroundColor(.brown)
            
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(dataManager.orders.prefix(9)) { order in
                    let owned = dataManager.resources[order.itemId] ?? 0
                    let canComplete = owned >= order.amount
                    let itemName = GameDataManager.chineseName(for: order.itemId)
                    
                    VStack(spacing: 6) {
                        Text(order.sourceName)
                            .font(.system(size: 13, weight: .black))
                            .foregroundColor(.brown)
                            .lineLimit(1)
                        
                        Divider()
                        
                        Text("\(itemName) ×\(order.amount)")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(canComplete ? .green : .primary)
                        
                        Text("目前：\(owned)")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                        
                        Text("+\(order.rewardGold)金 +\(order.rewardExp)經")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.orange)
                        
                        Button(action: {
                            dataManager.completeOrder(orderId: order.id)
                        }) {
                            Text(canComplete ? "交付" : "不足")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
                                .background(canComplete ? Color.green : Color.gray.opacity(0.6))
                                .cornerRadius(8)
                        }
                        .disabled(!canComplete)
                    }
                    .padding(8)
                    .background(Color.white.opacity(0.92))
                    .cornerRadius(12)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(canComplete ? Color.green : Color.brown.opacity(0.4), lineWidth: 2)
                    )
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
        .padding(22)
        .frame(maxWidth: 520)
        .background(Color(red: 0.99, green: 0.96, blue: 0.88))
        .cornerRadius(24)
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.brown, lineWidth: 4))
        .shadow(radius: 15)
    }
}
