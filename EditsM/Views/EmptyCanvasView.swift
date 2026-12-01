import PhotosUI
import SwiftUI
import UIKit

struct EmptyCanvasView: View {
    @Binding var selectedPickerItem: PhotosPickerItem?
    let isLoading: Bool
    let onShowGuide: (() -> Void)?
    let onTrySample: (FilmFilterPreset) -> Void

    @State private var showcase = SampleShowcaseProvider.shared

    private let featuredPreset: FilmFilterPreset = FilmFilterCatalog.sun200

    private var heroImage: UIImage? {
        showcase.image(for: featuredPreset)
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
        .onAppear {
            showcase.loadIfNeeded()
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
                        .id(showcase.isLoaded)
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
            .animation(.easeInOut(duration: 0.34), value: showcase.isLoaded)
        }
    }

    // MARK: - Floating Top Bar

    private var floatingTopBar: some View {
        HStack {
            HStack(spacing: 7) {
                Circle()
                    .fill(DarkroomTheme.accent)
                    .frame(width: 7, height: 7)

                Text("AmberRoll")
                    .font(.system(size: 18, weight: .semibold, design: .default))
                    .tracking(-0.2)
                    .foregroundStyle(DarkroomTheme.textPrimary)
            }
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
                        .fill(Color(hex: featuredPreset.swatchHex))
                        .frame(width: 6, height: 6)

                    Text("\(featuredPreset.codeBadge) · \(featuredPreset.brandLine)")
                        .font(DarkroomTheme.monoBadgeFont)
                        .tracking(0.9)
                        .foregroundStyle(DarkroomTheme.accent)
                }

                Text(featuredPreset.name)
                    .font(.system(size: 32, weight: .bold, design: .default))
                    .tracking(-0.8)
                    .foregroundStyle(DarkroomTheme.textPrimary)

                Text(featuredPreset.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(DarkroomTheme.textPrimary.opacity(0.68))
            }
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
                    onTrySample(featuredPreset)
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
