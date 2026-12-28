import SwiftUI

struct LandEventView: View {
    let gridCoord: String
    @ObservedObject var dataManager = GameDataManager.shared
    var onClose: () -> Void
    
    private var xy: (Int, Int) {
        let parts = gridCoord.split(separator: ",").compactMap { Int($0) }
        return (parts.first ?? 0, parts.last ?? 0)
    }
    
    var body: some View {
        let plot = dataManager.plots[gridCoord]
        let (gx, gy) = xy
        
        VStack(spacing: 16) {
            Text("土地 (\(gx), \(gy))")
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundColor(.brown)
            
            if let current = plot {
                let cnName = GameDataManager.chineseName(for: current.cropName)
                let remain = max(0, current.total - current.elapsed)
                
                VStack(spacing: 10) {
                    Text("目前種植：\(cnName)")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.green)
                    
                    Text("剩餘時間：\(GameDataManager.formatTime(seconds: remain))")
                        .font(.system(size: 19, weight: .semibold, design: .rounded))
                        .foregroundColor(.primary)
                    
                    Text("\(GameDataManager.formatTime(seconds: current.elapsed)) / \(GameDataManager.formatTime(seconds: current.total))")
                        .font(.system(size: 15))
                        .foregroundColor(.secondary)
                    
                    ProgressView(value: Double(current.elapsed), total: Double(max(1, current.total)))
                        .tint(current.isReady ? .orange : .green)
                        .scaleEffect(x: 1, y: 2.2, anchor: .center)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                    
                    if current.isReady {
                        Button(action: {
                            dataManager.harvestCrop(x: gx, y: gy)
                        }) {
                            Text("收成 \(cnName)！")
                                .font(.system(size: 20, weight: .black))
                                .foregroundColor(.white)
                                .padding(.horizontal, 24)
                                .padding(.vertical, 12)
                                .background(Color.orange)
                                .cornerRadius(16)
                        }
                    }
                }
            } else {
                Text("選擇要種植的作物")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundColor(.secondary)
                
                VStack(spacing: 10) {
                    ForEach(dataManager.cropDurations.keys.sorted(), id: \.self) { crop in
                        let totalSec = dataManager.cropDurations[crop] ?? 0
                        let cnName = GameDataManager.chineseName(for: crop)
                        Button(action: {
                            dataManager.plantCrop(x: gx, y: gy, cropName: crop)
                        }) {
                            HStack {
                                Text(cnName)
                                    .font(.system(size: 20, weight: .bold))
                                Spacer()
                                Text(GameDataManager.formatTime(seconds: totalSec))
                                    .font(.system(size: 16))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 12)
                            .background(Color.green)
                            .cornerRadius(14)
                        }
                    }
                }
            }
            
            Button(action: onClose) {
                Text("關閉")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 10)
                    .background(Color.gray)
                    .cornerRadius(14)
            }
            .padding(.top, 4)
        }
        .padding(26)
        .frame(maxWidth: 370)
        .background(Color(red: 0.99, green: 0.96, blue: 0.88))
        .cornerRadius(24)
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.brown, lineWidth: 4))
        .shadow(radius: 15)
    }
}
