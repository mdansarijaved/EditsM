import SwiftUI
import UIKit

struct CanvasPreviewView: View {
    let image: UIImage
    let dimensionsLabel: String
    let isLoading: Bool

    var body: some View {
        ZStack {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .shadow(color: .black.opacity(0.45), radius: 18, x: 0, y: 10)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .animation(.easeOut(duration: 0.2), value: image)

            if isLoading {
                ZStack {
                    Color.black.opacity(0.45)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    ProgressView()
                        .tint(DarkroomTheme.accent)
                        .padding(18)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(DarkroomTheme.surfaceElevated.opacity(0.95))
                        )
                }
                .padding(16)
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottomTrailing) {
            Text(dimensionsLabel)
                .font(DarkroomTheme.monoBadgeFont)
                .foregroundStyle(DarkroomTheme.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(
                    Capsule(style: .continuous)
                        .fill(DarkroomTheme.surface.opacity(0.85))
                        .overlay {
                            Capsule(style: .continuous)
                                .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                        }
                )
                .padding(.trailing, 20)
                .padding(.bottom, 12)
        }
    }
}
