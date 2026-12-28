import SwiftUI
import SpriteKit

struct ContentView: View {
    @State private var progress: CGFloat = 0.0
    @State private var isLoaded = false
    @ObservedObject var dataManager = GameDataManager.shared
    @State private var activeEvent: (name: String, coord: String)? = nil
    
    var body: some View {
        ZStack {
            if isLoaded {
                SpriteView(scene: FarmScene.makeScene { eventName, coord in
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        activeEvent = (eventName, coord)
                    }
                })
                .ignoresSafeArea()
                
                // 頂部狀態列：左上角等級經驗、右上角金幣
                VStack {
                    HStack {
                        // 左上角：等級與經驗值
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Lv.\(dataManager.level)")
                                .font(.system(size: 20, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                            let req = max(1, dataManager.expRequiredForCurrentLevel())
                            Text("EXP \(dataManager.exp)/\(req)")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.yellow)
                            ProgressView(value: Double(dataManager.exp), total: Double(req))
                                .tint(.yellow)
                                .frame(width: 110)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.45))
                        .cornerRadius(18)
                        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.8), lineWidth: 2))
                        .padding(.top, 20)
                        .padding(.leading, 24)
                        
                        Spacer()
                        
                        // 右上角：金幣
                        HStack(spacing: 10) {
                            if let path = Bundle.main.path(forResource: "gold", ofType: "png"),
                               let uiImage = UIImage(contentsOfFile: path) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 40, height: 40)
                            }
                            Text("\(dataManager.gold)")
                                .font(.system(size: 24, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                                .shadow(color: .black.opacity(0.6), radius: 2, x: 0, y: 1)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.45))
                        .cornerRadius(24)
                        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Color.yellow, lineWidth: 3))
                        .padding(.top, 20)
                        .padding(.trailing, 24)
                    }
                    Spacer()
                }
                
                if let event = activeEvent {
                    Color.black.opacity(0.35)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation { activeEvent = nil }
                        }
                    eventView(for: event.name, coord: event.coord)
                        .transition(.scale.combined(with: .opacity))
                }
            } else {
                if let path = Bundle.main.path(forResource: "loading_bg", ofType: "png"),
                   let uiImage = UIImage(contentsOfFile: path) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .ignoresSafeArea()
                } else {
                    Color(red: 0.68, green: 0.85, blue: 0.92).ignoresSafeArea()
                }
                
                VStack {
                    Spacer()
                    VStack(spacing: 12) {
                        Text("載入中... \(Int(progress * 100))%")
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                            .shadow(color: .black.opacity(0.6), radius: 3, x: 0, y: 2)
                        
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 22)
                                    .fill(Color.black.opacity(0.45))
                                    .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white, lineWidth: 5))
                                RoundedRectangle(cornerRadius: 18)
                                    .fill(
                                        LinearGradient(
                                            colors: [Color(red: 0.58, green: 0.88, blue: 0.25),
                                                     Color(red: 0.28, green: 0.68, blue: 0.16)],
                                            startPoint: .top, endPoint: .bottom
                                        )
                                    )
                                    .frame(width: max(0, (geo.size.width - 10) * progress))
                                    .padding(5)
                            }
                        }
                        .frame(height: 44)
                        .frame(maxWidth: 680)
                        .padding(.horizontal, 40)
                    }
                    .padding(.bottom, 70)
                }
                .onAppear { startLoading() }
            }
        }
    }
    
    @ViewBuilder
    private func eventView(for eventName: String, coord: String) -> some View {
        switch eventName {
        case "storehouse.swift":
            StorehouseEventView(gridCoord: coord) {
                withAnimation { activeEvent = nil }
            }
        case "land.swift":
            LandEventView(gridCoord: coord) {
                withAnimation { activeEvent = nil }
            }
        case "order.swift":
            OrderEventView(gridCoord: coord) {
                withAnimation { activeEvent = nil }
            }
        case "factory.swift":
            FactoryEventView(gridCoord: coord) {
                withAnimation { activeEvent = nil }
            }
        default:
            EmptyView()
        }
    }
    
    private func startLoading() {
        Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { timer in
            progress += 0.025
            if progress >= 1.0 {
                progress = 1.0
                timer.invalidate()
                withAnimation(.easeInOut(duration: 0.35)) { isLoaded = true }
            }
        }
    }
}
