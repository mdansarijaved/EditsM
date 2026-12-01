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
    /// Normalized horizontal roll travel in `-1...1`:
    /// negative = pulling film left (next frame rolls in from right),
    /// positive = pulling film right (previous frame rolls in from left).
    @State private var swipeProgress: CGFloat = 0
    /// `0` = locked full-bleed edge-to-edge photo, `1` = retracted into backlit 35mm celluloid film gate.
    @State private var gateOpen: CGFloat = 0
    @State private var isDraggingHorizontally = false
    @State private var lastSprocketNotch = 0
    @State private var pendingCommitDelta = 0
    @State private var swipeGeneration = 0

    private let presets = SampleShowcaseProvider.heroSwipePresets

    private var activePreset: FilmFilterPreset {
        presets[currentIndex]
    }

    private func preset(atOffset delta: Int) -> FilmFilterPreset {
        let count = presets.count
        return presets[(currentIndex + delta + count) % count]
    }

    private func wrappedIndex(offset delta: Int) -> Int {
        let count = presets.count
        return (currentIndex + delta + count) % count
    }

    private var incomingPreset: FilmFilterPreset? {
        if swipeProgress < -0.001 {
            return preset(atOffset: 1)
        } else if swipeProgress > 0.001 {
            return preset(atOffset: -1)
        }
        return nil
    }

    private var incomingIndex: Int {
        swipeProgress < 0 ? wrappedIndex(offset: 1) : wrappedIndex(offset: -1)
    }

    private var absoluteProgress: CGFloat {
        min(max(abs(swipeProgress), 0), 1)
    }

    private func indexCounterText(for index: Int) -> String {
        String(format: "%02d / %02d", index + 1, presets.count)
    }

    private func filmFrameMark(for index: Int) -> String {
        String(format: "%02dA", index + 1)
    }

    var body: some View {
        GeometryReader { outerProxy in
            let viewportWidth = max(outerProxy.size.width, 1)

            ZStack {
                filmGateHeroStage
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
                DragGesture(minimumDistance: 8, coordinateSpace: .local)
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

    // MARK: - Mechanical 35mm Film Advance Physics

    private func handleDragChanged(_ value: DragGesture.Value, viewportWidth: CGFloat) {
        let dx = value.translation.width
        let dy = value.translation.height

        if !isDraggingHorizontally {
            guard abs(dx) > 8, abs(dx) > abs(dy) * 1.1 else { return }

            if pendingCommitDelta != 0 {
                commitPendingTransitionImmediately()
            }

            isDraggingHorizontally = true
            lastSprocketNotch = 0
            swipeGeneration += 1

            // Retract the full-bleed photo into the 35mm celluloid film gate with tactile spring.
            UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.55)
            withAnimation(.spring(response: 0.26, dampingFraction: 0.80)) {
                gateOpen = 1.0
            }
        }

        // Map an 88% screen-width pull to advancing one full 35mm frame pitch.
        let travelDistance = viewportWidth * 0.88
        let clamped = min(max(dx / travelDistance, -1.0), 1.0)
        swipeProgress = clamped

        // Tactile film-advance sprocket gear clicks as the roll feeds past each perforation.
        let notch = Int((clamped * 5.0).rounded(.towardZero))
        if notch != lastSprocketNotch {
            lastSprocketNotch = notch
            UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.42)
        }
    }

    private func handleDragEnded(_ value: DragGesture.Value, viewportWidth: CGFloat) {
        guard isDraggingHorizontally else { return }
        isDraggingHorizontally = false
        lastSprocketNotch = 0

        let dx = value.translation.width
        let predictedDX = value.predictedEndTranslation.width
        let absP = abs(swipeProgress)
        let shouldCommit = absP >= 0.24 || abs(predictedDX) > viewportWidth * 0.34

        if shouldCommit {
            let delta = (swipeProgress < 0 || (swipeProgress == 0 && dx < 0)) ? 1 : -1
            let targetProgress: CGFloat = delta > 0 ? -1.0 : 1.0

            // Mechanical camera shutter-lock haptic as the new frame clicks into the gate.
            UIImpactFeedbackGenerator(style: .medium).impactOccurred(intensity: 0.82)

            pendingCommitDelta = delta
            swipeGeneration += 1
            let capturedGeneration = swipeGeneration
            let count = presets.count

            // Stage 1: Advance the roll sharply until the next frame locks dead-center in the gate.
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                swipeProgress = targetProgress
            } completion: {
                guard self.swipeGeneration == capturedGeneration else { return }

                // Atomically swap index while still seated at 100% of the new frame (zero jump).
                var noAnim = Transaction()
                noAnim.disablesAnimations = true
                withTransaction(noAnim) {
                    self.currentIndex = (self.currentIndex + delta + count) % count
                    self.pendingCommitDelta = 0
                    self.swipeProgress = 0
                }

                // Stage 2: Expand smoothly out of the celluloid film gate back to full-bleed OLED.
                withAnimation(.spring(response: 0.34, dampingFraction: 0.88)) {
                    self.gateOpen = 0.0
                }
            }
        } else {
            swipeGeneration += 1
            withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                swipeProgress = 0
                gateOpen = 0
            }
        }
    }

    private func commitPendingTransitionImmediately() {
        let count = presets.count
        guard count > 0, pendingCommitDelta != 0 else { return }
        var noAnim = Transaction()
        noAnim.disablesAnimations = true
        withTransaction(noAnim) {
            currentIndex = (currentIndex + pendingCommitDelta + count) % count
            pendingCommitDelta = 0
            swipeProgress = 0
            swipeGeneration += 1
        }
    }

    // MARK: - 35mm Film-Gate Light-Table Hero

    private var filmGateHeroStage: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let open = gateOpen
            let progress = absoluteProgress

            // Interpolate smoothly from 100% full-bleed (open == 0) into a continuous 35mm celluloid film roll (open == 1),
            // framed cleanly between the top wordmark and bottom readout so both sprocket rails stay fully visible.
            let frameWidth = width * (1.0 - 0.16 * open)
            let frameHeight = height * (1.0 - 0.44 * open)
            let totalFrameWidth = frameWidth + 18.0 * open
            let framePitch = totalFrameWidth
            let stripRailHeight: CGFloat = 38 * open

            // Warm analog light-leak shimmer peaks mid-advance between frames.
            let leakIntensity = sin(progress * .pi) * open

            ZStack {
                // Backlit darkroom inspection light-table glowing softly behind the perforated celluloid
                lightTableBackdrop(width: width, height: height, intensity: open)

                // Continuous 3-frame 35mm celluloid film ribbon advancing smoothly through the gate
                ZStack {
                    ForEach([-1, 0, 1], id: \.self) { slot in
                        if slot == 0 || open > 0.01 {
                            let slotPreset = preset(atOffset: slot)
                            let slotIndex = wrappedIndex(offset: slot)
                            let relativePos = CGFloat(slot) + swipeProgress
                            let xOffset = relativePos * framePitch
                            let spoolAngle = Double(-relativePos) * 11.0 * Double(open)
                            let depthScale = 1.0 - min(abs(relativePos), 1.0) * 0.04 * open

                            celluloidFilmFrame(
                                preset: slotPreset,
                                index: slotIndex,
                                frameWidth: frameWidth,
                                frameHeight: frameHeight,
                                railHeight: stripRailHeight,
                                open: open
                            )
                            .scaleEffect(depthScale)
                            .rotation3DEffect(
                                .degrees(spoolAngle),
                                axis: (x: 0, y: 1, z: 0),
                                perspective: 0.62
                            )
                            .offset(x: xOffset, y: -36 * open)
                            .zIndex(slot == 0 ? 1.0 - Double(progress) : Double(progress))
                        }
                    }
                }

                // Organic warm orange-amber film light-leak flare kissing the gate during advance
                if leakIntensity > 0.01 {
                    analogLightLeakOverlay(width: width, height: height, intensity: leakIntensity, swipingLeft: swipeProgress < 0)
                        .allowsHitTesting(false)
                }

                // Top status-bar scrim (fades slightly while inspecting the film strip)
                VStack(spacing: 0) {
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.62 * (1.0 - 0.35 * open)),
                            Color.black.opacity(0.22 * (1.0 - 0.5 * open)),
                            Color.clear
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: height * 0.24)

                    Spacer()
                }
                .allowsHitTesting(false)

                // Bottom darkroom fade melting seamlessly into controls (recedes softly while inspecting the film strip)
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
                    .frame(height: height * (0.44 - 0.14 * open))
                }
                .allowsHitTesting(false)
            }
            .animation(.easeInOut(duration: 0.24), value: showcase.hasRendered(activePreset))
        }
    }

    private func lightTableBackdrop(width: CGFloat, height: CGFloat, intensity: CGFloat) -> some View {
        ZStack {
            DarkroomTheme.canvasBackground

            if intensity > 0.005 {
                RadialGradient(
                    colors: [
                        Color(hex: 0x3A2510).opacity(0.68 * intensity),
                        Color(hex: 0x1A120B).opacity(0.55 * intensity),
                        DarkroomTheme.canvasBackground
                    ],
                    center: UnitPoint(x: 0.5, y: 0.46),
                    startRadius: 24,
                    endRadius: max(width, height) * 0.52
                )
            }
        }
    }

    /// A single physical 35mm celluloid frame with integrated backlit sprocket rails & edge markings.
    private func celluloidFilmFrame(
        preset: FilmFilterPreset,
        index: Int,
        frameWidth: CGFloat,
        frameHeight: CGFloat,
        railHeight: CGFloat,
        open: CGFloat
    ) -> some View {
        let totalHeight = frameHeight + railHeight * 2.0
        let totalWidth = frameWidth + 18.0 * open

        return VStack(spacing: 0) {
            if railHeight > 0.5 {
                celluloidRail(
                    leadingText: "▶ \(filmFrameMark(for: index))",
                    trailingText: "AMBERROLL · \(preset.codeBadge)",
                    width: totalWidth,
                    height: railHeight,
                    opacity: Double(open),
                    isTop: true
                )
            }

            ZStack {
                if let img = showcase.image(for: preset) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: frameWidth, height: frameHeight)
                        .clipped()
                } else {
                    DarkroomTheme.surface
                        .frame(width: frameWidth, height: frameHeight)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 4 * open, style: .continuous))
            .overlay {
                if open > 0.02 {
                    RoundedRectangle(cornerRadius: 4 * open, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12 * open), lineWidth: 0.75)
                }
            }
            .padding(.horizontal, 9 * open)

            if railHeight > 0.5 {
                celluloidRail(
                    leadingText: preset.brandLine,
                    trailingText: "\(filmFrameMark(for: index)) ◀",
                    width: totalWidth,
                    height: railHeight,
                    opacity: Double(open),
                    isTop: false
                )
            }
        }
        .frame(width: totalWidth, height: totalHeight)
        .background {
            if open > 0.01 {
                Rectangle()
                    .fill(Color(red: 0.036, green: 0.032, blue: 0.028).opacity(open))
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(Color.white.opacity(0.12 * open))
                            .frame(height: 0.75)
                    }
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(Color.white.opacity(0.10 * open))
                            .frame(height: 0.75)
                    }
                    .shadow(color: .black.opacity(0.70 * open), radius: 24 * open, x: 0, y: 12 * open)
            }
        }
    }

    private func celluloidRail(
        leadingText: String,
        trailingText: String,
        width: CGFloat,
        height: CGFloat,
        opacity: Double,
        isTop: Bool
    ) -> some View {
        VStack(spacing: 4) {
            if isTop {
                railTextRow(leading: leadingText, trailing: trailingText)
                sprocketHolesRow
            } else {
                sprocketHolesRow
                railTextRow(leading: leadingText, trailing: trailingText)
            }
        }
        .padding(.horizontal, 12)
        .frame(width: width, height: height)
        .opacity(opacity)
        .clipped()
    }

    private func railTextRow(leading: String, trailing: String) -> some View {
        HStack {
            Text(leading)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(Color(hex: 0xF0A63E).opacity(0.88))
            Spacer()
            Text(trailing)
                .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(Color(hex: 0xF0A63E).opacity(0.62))
        }
    }

    private var sprocketHolesRow: some View {
        HStack(spacing: 12) {
            ForEach(0..<11, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(hex: 0xE8B974).opacity(0.32),
                                Color(hex: 0x8F632E).opacity(0.22)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                            .strokeBorder(Color.black.opacity(0.65), lineWidth: 0.75)
                    }
                    .frame(width: 14, height: 9)
            }
        }
    }

    /// Subtle authentic analog orange-crimson edge light-leak during film advance.
    private func analogLightLeakOverlay(
        width: CGFloat,
        height: CGFloat,
        intensity: CGFloat,
        swipingLeft: Bool
    ) -> some View {
        RadialGradient(
            colors: [
                Color(hex: 0xFF7A2F).opacity(0.34 * intensity),
                Color(hex: 0xF5B94E).opacity(0.16 * intensity),
                Color.clear
            ],
            center: UnitPoint(x: swipingLeft ? 0.92 : 0.08, y: 0.42),
            startRadius: 10,
            endRadius: width * 0.72
        )
        .frame(width: width, height: height)
        .blendMode(.screen)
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
                    matching: .any(of: [.images, .videos]),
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
                        Text(isLoading ? "Developing…" : "Choose Photo or Video")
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
