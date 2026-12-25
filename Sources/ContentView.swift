import SwiftUI
import SpriteKit

struct ContentView: View {
    @State private var progress: CGFloat = 0.0
    @State private var isLoaded = false
    
    var body: some View {
        ZStack {
            if isLoaded {
                // 進入無限大 2D 等角草坪世界
                SpriteView(scene: FarmScene.makeScene())
                    .ignoresSafeArea()
            } else {
                // 滿版農場啟動圖 + 卡通農場風大進度條
                Image("loading_bg")
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                
                VStack {
                    Spacer()
                    VStack(spacing: 12) {
                        Text("載入中... \(Int(progress * 100))%")
                            .font(.system(size: 28, weight: .black, design: .rounded))
                            .foregroundColor(.white)
                            .shadow(color: .black.opacity(0.6), radius: 3, x: 0, y: 2)
                        
                        // 加粗大尺寸進度條（卡通農場風格）
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                RoundedRectangle(cornerRadius: 22)
                                    .fill(Color.black.opacity(0.45))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 22)
                                            .stroke(Color.white, lineWidth: 5)
                                    )
                                
                                RoundedRectangle(cornerRadius: 18)
                                    .fill(
                                        LinearGradient(
                                            colors: [Color(red: 0.58, green: 0.88, blue: 0.25),
                                                     Color(red: 0.28, green: 0.68, blue: 0.16)],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .frame(width: max(0, (geo.size.width - 10) * progress))
                                    .padding(5)
                            }
                        }
                        .frame(height: 44) // 夠大夠顯眼
                        .frame(maxWidth: 680)
                        .padding(.horizontal, 40)
                    }
                    .padding(.bottom, 70)
                }
                .onAppear {
                    startLoading()
                }
            }
        }
    }
    
    private func startLoading() {
        Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { timer in
            progress += 0.025
            if progress >= 1.0 {
                progress = 1.0
                timer.invalidate()
                withAnimation(.easeInOut(duration: 0.35)) {
                    isLoaded = true
                }
            }
        }
    }
}
