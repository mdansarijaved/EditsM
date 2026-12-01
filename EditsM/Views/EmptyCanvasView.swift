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
    /// Signed normalized wipe progress in `-1...1`:
    /// negative = swiping left (next stock peels in from right edge),
    /// positive = swiping right (previous stock peels in from left edge).
    @State private var swipeProgress: CGFloat = 0
    @State private var isDraggingHorizontally = false
    @State private var crossedCommitThreshold = false
    @State private var pendingCommitDelta = 0
    @State private var swipeGeneration = 0

    private let presets = SampleShowcaseProvider.heroSwipePresets

    private var activePreset: FilmFilterPreset {
        presets[currentIndex]
    }

    private var nextPreset: FilmFilterPreset {
        presets[(currentIndex + 1) % presets.count]
    }

    private var previousPreset: FilmFilterPreset {
        presets[(currentIndex - 1 + presets.count) % presets.count]
    }

    /// Preset currently being revealed underneath the finger during a drag.
    private var incomingPreset: FilmFilterPreset? {
        if swipeProgress < -0.001 {
            return nextPreset
        } else if swipeProgress > 0.001 {
            return previousPreset
        }
        return nil
    }

    private var absoluteProgress: CGFloat {
        min(max(abs(swipeProgress), 0), 1)
    }

    private func indexCounterText(for index: Int) -> String {
        String(format: "%02d / %02d", index + 1, presets.count)
    }

    private var incomingIndex: Int {
        if swipeProgress < 0 {
            return (currentIndex + 1) % presets.count
        }
        return (currentIndex - 1 + presets.count) % presets.count
    }

    var body: some View {
        GeometryReader { outerProxy in
            let viewportWidth = max(outerProxy.size.width, 1)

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
                DragGesture(minimumDistance: 10, coordinateSpace: .local)
                    .onChanged { value in
                        handleDragChanged(value, viewportWidth: viewportWidth)
                    }
                    .onEnded { value in
                        handleDragEnded(value, viewportWidth: viewportWidth)
                    }
            )
        }
        .onAppear {
            showcase.loadIfNeeded()
        }
    }

    // MARK: - Interactive Gesture Physics

    private func handleDragChanged(_ value: DragGesture.Value, viewportWidth: CGFloat) {
        let dx = value.translation.width
        let dy = value.translation.height

        if !isDraggingHorizontally {
            // Wait until direction is clearly horizontal before engaging the optical wipe.
            guard abs(dx) > 10, abs(dx) > abs(dy) * 1.15 else { return }

            // If a previous spring completion was still settling, finalize it immediately
            // so rapid-fire swiping feels instantaneous with zero stutter.
            if pendingCommitDelta != 0 {
                commitPendingTransitionImmediately()
            }
            isDraggingHorizontally = true
            crossedCommitThreshold = false
        }

        // Map an 82%-width thumb sweep to a full 100% edge-to-edge optical curtain wipe.
        let travelDistance = viewportWidth * 0.82
        let rawProgress = dx / travelDistance
        let clamped = min(max(rawProgress, -1.0), 1.0)
        swipeProgress = clamped

        let absP = abs(clamped)
        if absP >= 0.26 && !crossedCommitThreshold {
            crossedCommitThreshold = true
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.75)
        } else if absP < 0.20 && crossedCommitThreshold {
            crossedCommitThreshold = false
        }
    }

    private func handleDragEnded(_ value: DragGesture.Value, viewportWidth: CGFloat) {
        guard isDraggingHorizontally else { return }
        isDraggingHorizontally = false
        crossedCommitThreshold = false

        let dx = value.translation.width
        let predictedDX = value.predictedEndTranslation.width
        let absP = abs(swipeProgress)
        let shouldCommit = absP >= 0.26 || abs(predictedDX) > viewportWidth * 0.36

        if shouldCommit {
            let delta = (swipeProgress < 0 || (swipeProgress == 0 && dx < 0)) ? 1 : -1
            let targetProgress: CGFloat = delta > 0 ? -1.0 : 1.0

            UIImpactFeedbackGenerator(style: .light).impactOccurred()

            pendingCommitDelta = delta
            swipeGeneration += 1
            let capturedGeneration = swipeGeneration
            let count = presets.count

            withAnimation(.spring(response: 0.34, dampingFraction: 0.88)) {
                swipeProgress = targetProgress
            } completion: {
                guard self.swipeGeneration == capturedGeneration else { return }
                self.currentIndex = (self.currentIndex + delta + count) % count
                self.pendingCommitDelta = 0
                self.swipeProgress = 0
            }
        } else {
            swipeGeneration += 1
            withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                swipeProgress = 0
            }
        }
    }

    private func commitPendingTransitionImmediately() {
        let count = presets.count
        guard count > 0, pendingCommitDelta != 0 else { return }
        currentIndex = (currentIndex + pendingCommitDelta + count) % count
        pendingCommitDelta = 0
        swipeGeneration += 1
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            swipeProgress = 0
        }
    }

    // MARK: - Full-Bleed Live Optical Curtain Hero

    private var heroBackgroundLayer: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let progress = absoluteProgress
            let isSwipingLeft = swipeProgress < 0

            // Subtle optical lens breathing synchronized across both layers so they stay
            // pixel-locked across the live split seam.
            let breathScale: CGFloat = 1.0 + sin(progress * .pi) * 0.024

            // Seam sweeps right-to-left when swiping left, left-to-right when swiping right.
            let seamX: CGFloat = isSwipingLeft
                ? width * (1.0 - progress)
                : width * progress

            let seamIntensity = sin(progress * .pi)

            ZStack {
                DarkroomTheme.canvasBackground

                // Base (current) film stock layer
                if let baseImage = showcase.image(for: activePreset) {
                    Image(uiImage: baseImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: width, height: height)
                        .scaleEffect(breathScale)
                        .clipped()
                }

                // Incoming film stock layer peeled across the lens directly under the finger
                if let incoming = incomingPreset,
                   progress > 0.001,
                   let incomingImage = showcase.image(for: incoming) {
                    let revealWidth = max(0, width * progress)

                    Image(uiImage: incomingImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: width, height: height)
                        .scaleEffect(breathScale)
                        .clipped()
                        .mask(alignment: isSwipingLeft ? .trailing : .leading) {
                            Rectangle()
                                .frame(width: revealWidth, height: height)
                        }
                }

                // Luminous amber darkroom shutter / film-burn light-leak seam at the split edge
                if progress > 0.004 && progress < 0.996 {
                    opticalShutterSeam(height: height, intensity: seamIntensity)
                        .position(x: seamX, y: height * 0.5)
                        .allowsHitTesting(false)
                }

                // Subtle top scrim for status bar & brand legibility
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
                    .frame(height: height * 0.24)

                    Spacer()
                }

                // Continuous bottom darkroom fade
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
                    .frame(height: height * 0.46)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: showcase.hasRendered(activePreset))
        }
    }

    /// Warm amber-gold optical light-leak & fine specular filament riding the split wipe edge.
    private func opticalShutterSeam(height: CGFloat, intensity: CGFloat) -> some View {
        ZStack {
            // Soft amber film-burn halo straddling the seam
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.0),
                    .init(color: Color(hex: 0xE8822A).opacity(0.24 * intensity), location: 0.30),
                    .init(color: Color(hex: 0xF8CC6C).opacity(0.58 * intensity), location: 0.50),
                    .init(color: Color(hex: 0xE8822A).opacity(0.24 * intensity), location: 0.70),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: 68, height: height)
            .blendMode(.screen)

            // Crisp luminous glass filament edge
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.15 * intensity),
                            Color(hex: 0xFFE9B3).opacity(0.95 * intensity),
                            Color.white.opacity(0.20 * intensity)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 1.5, height: height)
                .shadow(color: DarkroomTheme.accent.opacity(0.85 * intensity), radius: 8, x: 0, y: 0)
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
        let progress = absoluteProgress
        let direction: CGFloat = swipeProgress < 0 ? -1.0 : 1.0
        let outgoingOpacity = Double(max(0, 1.0 - progress * 1.65))
        let incomingOpacity = Double(max(0, (progress - 0.22) / 0.78))

        return VStack(alignment: .leading, spacing: 20) {
            ZStack(alignment: .leading) {
                stockReadoutBlock(preset: activePreset, index: currentIndex)
                    .opacity(outgoingOpacity)
                    .offset(x: direction * progress * 44)

                if let incoming = incomingPreset, progress > 0.01 {
                    stockReadoutBlock(preset: incoming, index: incomingIndex)
                        .opacity(incomingOpacity)
                        .offset(x: -direction * (1.0 - progress) * 44)
                }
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

    private func stockReadoutBlock(preset: FilmFilterPreset, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Circle()
                    .fill(Color(hex: preset.swatchHex))
                    .frame(width: 6, height: 6)

                Text("\(preset.codeBadge) · \(preset.brandLine)")
                    .font(DarkroomTheme.monoBadgeFont)
                    .tracking(0.9)
                    .foregroundStyle(DarkroomTheme.accent)

                Spacer()

                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 9, weight: .semibold))
                    Text(indexCounterText(for: index))
                        .font(DarkroomTheme.monoBadgeFont)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                }
                .foregroundStyle(DarkroomTheme.textPrimary.opacity(0.48))
            }

            Text(preset.name)
                .font(.system(size: 32, weight: .bold, design: .default))
                .tracking(-0.8)
                .foregroundStyle(DarkroomTheme.textPrimary)

            Text(preset.subtitle)
                .font(.subheadline)
                .foregroundStyle(DarkroomTheme.textPrimary.opacity(0.68))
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
