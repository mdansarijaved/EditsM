import PhotosUI
import SwiftUI
import UIKit

struct EmptyCanvasView: View {
    @Binding var selectedPickerItem: PhotosPickerItem?
    let isLoading: Bool
    let onShowGuide: (() -> Void)?
    let onTrySample: (FilmFilterPreset) -> Void

    @State private var showcase = SampleShowcaseProvider.shared
    @State private var activePreset: FilmFilterPreset = FilmFilterCatalog.sun200

    private let previewPresets: [FilmFilterPreset] = [
        FilmFilterCatalog.sun200,
        FilmFilterCatalog.portrait400,
        FilmFilterCatalog.tungsten800T,
        FilmFilterCatalog.noir400,
        .original
    ]

    private var activeHeroImage: UIImage? {
        showcase.image(for: activePreset)
    }

    var body: some View {
        ZStack {
            // Edge-to-edge full-bleed live film photograph + seamless darkroom scrims
            heroBackgroundLayer
                .ignoresSafeArea()

            // Safe-area foreground with clear top-to-bottom visual rhythm
            VStack(spacing: 0) {
                floatingTopBar
                    .padding(.top, 8)

                Spacer()

                editorialBottomStage
                    .padding(.bottom, 14)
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

                if let heroImage = activeHeroImage {
                    Image(uiImage: heroImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                        .id("\(activePreset.id)_\(showcase.isLoaded)")
                        .transition(.opacity)
                }

                // Subtle top scrim so status bar & floating brand read cleanly over bright skies
                VStack(spacing: 0) {
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.62),
                            Color.black.opacity(0.24),
                            Color.clear
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: proxy.size.height * 0.24)

                    Spacer()
                }

                // Continuous bottom darkroom fade melting the photo smoothly into the controls
                VStack(spacing: 0) {
                    Spacer()

                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: DarkroomTheme.canvasBackground.opacity(0.45), location: 0.28),
                            .init(color: DarkroomTheme.canvasBackground.opacity(0.88), location: 0.60),
                            .init(color: DarkroomTheme.canvasBackground, location: 0.84),
                            .init(color: DarkroomTheme.canvasBackground, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: proxy.size.height * 0.54)
                }
            }
            .animation(.easeInOut(duration: 0.34), value: "\(activePreset.id)_\(showcase.isLoaded)")
        }
    }

    // MARK: - Floating Top Bar

    private var floatingTopBar: some View {
        HStack {
            HStack(spacing: 8) {
                Circle()
                    .fill(DarkroomTheme.accent)
                    .frame(width: 8, height: 8)
                    .shadow(color: DarkroomTheme.accent.opacity(0.65), radius: 6, x: 0, y: 0)

                Text("AmberRoll")
                    .font(.system(size: 18, weight: .semibold))
                    .tracking(0.3)
                    .foregroundStyle(DarkroomTheme.textPrimary)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(
                Capsule(style: .continuous)
                    .fill(.ultraThinMaterial)
                    .environment(\.colorScheme, .dark)
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                    }
            )

            Spacer()

            if let onShowGuide {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    onShowGuide()
                } label: {
                    Image(systemName: "questionmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DarkroomTheme.textPrimary)
                        .frame(width: 36, height: 36)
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
        VStack(alignment: .leading, spacing: 18) {
            // 1. Quiet live stock caption + crisp editorial title
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 7) {
                    Circle()
                        .fill(Color(hex: activePreset.swatchHex))
                        .frame(width: 7, height: 7)

                    Text("\(activePreset.codeBadge) · \(activePreset.brandLine)")
                        .font(DarkroomTheme.monoBadgeFont)
                        .tracking(1.1)
                        .foregroundStyle(DarkroomTheme.accent)
                }
                .animation(.easeOut(duration: 0.2), value: activePreset.id)

                Text("Real film color,\neffortlessly.")
                    .font(.system(size: 33, weight: .semibold, design: .serif))
                    .lineSpacing(1)
                    .foregroundStyle(DarkroomTheme.textPrimary)
            }
            .padding(.horizontal, 20)

            // 2. Interactive live film-stock switcher pills
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(previewPresets) { preset in
                        let isSelected = preset.id == activePreset.id
                        Button {
                            guard !isSelected else { return }
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            activePreset = preset
                        } label: {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(Color(hex: preset.swatchHex))
                                    .frame(width: 6, height: 6)

                                Text(preset.name)
                                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                                    .foregroundStyle(
                                        isSelected ? DarkroomTheme.textPrimary : DarkroomTheme.textPrimary.opacity(0.72)
                                    )
                            }
                            .padding(.horizontal, 13)
                            .padding(.vertical, 8)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(
                                        isSelected
                                            ? DarkroomTheme.accent.opacity(0.24)
                                            : Color.white.opacity(0.08)
                                    )
                                    .overlay {
                                        Capsule(style: .continuous)
                                            .strokeBorder(
                                                isSelected
                                                    ? DarkroomTheme.accent.opacity(0.8)
                                                    : Color.white.opacity(0.14),
                                                lineWidth: 1
                                            )
                                    }
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
            }

            // 3. Single balanced action row: primary Photo Picker + compact open-in-editor icon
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
