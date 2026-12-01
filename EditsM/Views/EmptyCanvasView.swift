import PhotosUI
import SwiftUI
import UIKit

struct EmptyCanvasView: View {
    @Binding var selectedPickerItem: PhotosPickerItem?
    let isLoading: Bool
    let onShowGuide: (() -> Void)?
    let onTrySample: (FilmFilterPreset) -> Void

    @State private var showcase = SampleShowcaseProvider.shared
    @State private var currentIndex = 0

    private let presets = SampleShowcaseProvider.heroSwipePresets

    private var activePreset: FilmFilterPreset {
        presets[currentIndex]
    }

    private var heroImage: UIImage? {
        showcase.image(for: activePreset)
    }

    private var heroRenderKey: String {
        "\(activePreset.id)_\(showcase.hasRendered(activePreset))"
    }

    private var indexCounterText: String {
        String(format: "%02d / %02d", currentIndex + 1, presets.count)
    }

    var body: some View {
        ZStack {
            heroBackgroundLayer
                .ignoresSafeArea()

            VStack(spacing: 0) {
                floatingTopBar
                    .padding(.top, 8)

                Spacer()

                editorialBottomStage
                    .padding(.bottom, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 24, coordinateSpace: .local)
                .onEnded { value in
                    let dx = value.translation.width
                    let dy = value.translation.height
                    guard abs(dx) > abs(dy) else { return }

                    let predictedDX = value.predictedEndTranslation.width
                    guard abs(dx) > 36 || abs(predictedDX) > 90 else { return }

                    if dx < 0 {
                        advancePreset(by: 1)
                    } else {
                        advancePreset(by: -1)
                    }
                }
        )
        .onAppear {
            showcase.loadIfNeeded()
        }
    }

    private func advancePreset(by delta: Int) {
        let count = presets.count
        guard count > 0 else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation(.easeInOut(duration: 0.28)) {
            currentIndex = (currentIndex + delta + count) % count
        }
    }

    // MARK: - Full-Bleed Live Hero Canvas

    private var heroBackgroundLayer: some View {
        GeometryReader { proxy in
            ZStack {
                DarkroomTheme.canvasBackground

                if let heroImage {
                    Image(uiImage: heroImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                        .id(heroRenderKey)
                        .transition(.opacity)
                }

                VStack(spacing: 0) {
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.62),
                            Color.black.opacity(0.22),
                            Color.clear
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: proxy.size.height * 0.24)

                    Spacer()
                }

                VStack(spacing: 0) {
                    Spacer()

                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: DarkroomTheme.canvasBackground.opacity(0.45), location: 0.30),
                            .init(color: DarkroomTheme.canvasBackground.opacity(0.88), location: 0.64),
                            .init(color: DarkroomTheme.canvasBackground, location: 0.88),
                            .init(color: DarkroomTheme.canvasBackground, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: proxy.size.height * 0.46)
                }
            }
            .animation(.easeInOut(duration: 0.30), value: heroRenderKey)
        }
    }

    // MARK: - Floating Top Bar

    private var floatingTopBar: some View {
        HStack {
            Text("AmberRoll")
                .font(.system(size: 18, weight: .semibold, design: .default))
                .tracking(-0.2)
                .foregroundStyle(DarkroomTheme.textPrimary)
                .shadow(color: .black.opacity(0.45), radius: 8, x: 0, y: 2)

            Spacer()

            if let onShowGuide {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    onShowGuide()
                } label: {
                    Image(systemName: "questionmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DarkroomTheme.textPrimary)
                        .frame(width: 34, height: 34)
                        .background(
                            Circle()
                                .fill(.ultraThinMaterial)
                                .environment(\.colorScheme, .dark)
                                .overlay {
                                    Circle()
                                        .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
                                }
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open quick guide")
            }
        }
        .padding(.horizontal, 20)
    }

    // MARK: - Editorial Bottom Stage

    private var editorialBottomStage: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color(hex: activePreset.swatchHex))
                        .frame(width: 6, height: 6)

                    Text("\(activePreset.codeBadge) · \(activePreset.brandLine)")
                        .font(DarkroomTheme.monoBadgeFont)
                        .tracking(0.9)
                        .foregroundStyle(DarkroomTheme.accent)

                    Spacer()

                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 9, weight: .semibold))
                        Text(indexCounterText)
                            .font(DarkroomTheme.monoBadgeFont)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9, weight: .semibold))
                    }
                    .foregroundStyle(DarkroomTheme.textPrimary.opacity(0.48))
                }

                Text(activePreset.name)
                    .font(.system(size: 32, weight: .bold, design: .default))
                    .tracking(-0.8)
                    .foregroundStyle(DarkroomTheme.textPrimary)

                Text(activePreset.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(DarkroomTheme.textPrimary.opacity(0.68))
            }
            .id(activePreset.id)
            .transition(.opacity)
            .animation(.easeOut(duration: 0.22), value: activePreset.id)
            .padding(.horizontal, 20)

            HStack(spacing: 10) {
                PhotosPicker(
                    selection: $selectedPickerItem,
                    matching: .images,
                    photoLibrary: .shared()
                ) {
                    HStack(spacing: 8) {
                        if isLoading {
                            ProgressView()
                                .controlSize(.small)
                                .tint(DarkroomTheme.accentForeground)
                        } else {
                            Image(systemName: "photo.badge.plus")
                                .font(.system(size: 16, weight: .semibold))
                        }
                        Text(isLoading ? "Developing…" : "Choose Photo")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .foregroundStyle(DarkroomTheme.accentForeground)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(hex: 0xF5C463),
                                        DarkroomTheme.accent
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .shadow(color: DarkroomTheme.accent.opacity(0.32), radius: 16, x: 0, y: 6)
                    )
                }
                .disabled(isLoading)
                .buttonStyle(.plain)

                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    onTrySample(activePreset)
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(DarkroomTheme.textPrimary)
                        .frame(width: 54, height: 54)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(DarkroomTheme.surfaceElevated)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                                }
                        )
                }
                .disabled(isLoading)
                .buttonStyle(.plain)
                .accessibilityLabel("Open sample photo in editor")
            }
            .padding(.horizontal, 20)
        }
    }
}

#Preview {
    EmptyCanvasView(
        selectedPickerItem: .constant(nil),
        isLoading: false,
        onShowGuide: {},
        onTrySample: { _ in }
    )
    .preferredColorScheme(.dark)
}
