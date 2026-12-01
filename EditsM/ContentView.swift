import SwiftUI

struct ContentView: View {
    @AppStorage("amberroll.hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var isReplayingGuide = false

    var body: some View {
        ZStack {
            if hasCompletedOnboarding {
                EditorView(onShowGuide: {
                    isReplayingGuide = true
                })
                .transition(.opacity)
            } else {
                OnboardingGuideView {
                    withAnimation(.easeInOut(duration: 0.28)) {
                        hasCompletedOnboarding = true
                    }
                }
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.28), value: hasCompletedOnboarding)
        .fullScreenCover(isPresented: $isReplayingGuide) {
            OnboardingGuideView {
                isReplayingGuide = false
            }
            .preferredColorScheme(.dark)
        }
    }
}

#Preview {
    ContentView()
        .preferredColorScheme(.dark)
}
