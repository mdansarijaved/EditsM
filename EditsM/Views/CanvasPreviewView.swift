import SwiftUI
import UIKit

struct CanvasPreviewView: View {
    let image: UIImage
    let originalImage: UIImage
    let dimensionsLabel: String
    let activeStatusLabel: String?
    let hasActiveEdits: Bool
    let isLoading: Bool

    @State private var isComparingOriginal = false

    private var shownImage: UIImage {
        (isComparingOriginal && hasActiveEdits) ? originalImage : image
    }

    var body: some View {
        ZStack {
            Image(uiImage: shownImage)
                .resizable()
                .scaledToFit()
                .allowedDynamicRange(.high)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .shadow(color: .black.opacity(0.45), radius: 18, x: 0, y: 10)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in
                            guard hasActiveEdits, !isComparingOriginal else { return }
                            isComparingOriginal = true
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        }
                        .onEnded { _ in
                            if isComparingOriginal {
                                isComparingOriginal = false
                            }
                        }
                )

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
        .overlay(alignment: .top) {
            if isComparingOriginal && hasActiveEdits {
                HStack(spacing: 6) {
                    Circle()
                        .fill(DarkroomTheme.accent)
                        .frame(width: 6, height: 6)
                    Text("ORIGINAL")
                        .font(DarkroomTheme.monoBadgeFont)
                        .foregroundStyle(DarkroomTheme.textPrimary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.black.opacity(0.76))
                        .overlay {
                            Capsule(style: .continuous)
                                .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                        }
                )
                .padding(.top, 14)
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottom) {
            HStack {
                if let activeStatusLabel {
                    Text(isComparingOriginal ? "HOLDING ORIGINAL" : activeStatusLabel)
                        .font(DarkroomTheme.monoBadgeFont)
                        .foregroundStyle(isComparingOriginal ? DarkroomTheme.textPrimary : DarkroomTheme.accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(
                            Capsule(style: .continuous)
                                .fill(DarkroomTheme.surface.opacity(0.88))
                                .overlay {
                                    Capsule(style: .continuous)
                                        .strokeBorder(
                                            isComparingOriginal ? DarkroomTheme.border : DarkroomTheme.accent.opacity(0.35),
                                            lineWidth: 1
                                        )
                                }
                        )
                }

                Spacer()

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
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 10)
            .allowsHitTesting(false)
        }
        .animation(.easeOut(duration: 0.14), value: isComparingOriginal)
        .onChange(of: hasActiveEdits) { _, isActive in
            if !isActive {
                isComparingOriginal = false
            }
        }
    }
}
