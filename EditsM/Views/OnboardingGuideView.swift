import SwiftUI
import UIKit

struct OnboardingGuideView: View {
    let onFinish: () -> Void

    @State private var currentPage = 0
    @State private var isComparingSlideTwo = false
    @State private var showcase = SampleShowcaseProvider.shared

    private let totalPages = 3

    private var sunFrame: ShowcaseFrame? {
        showcase.frames.first(where: { $0.preset.id == FilmFilterCatalog.sun200.id }) ?? showcase.frames.first
    }

    private var tungstenFrame: ShowcaseFrame? {
        showcase.frames.first(where: { $0.preset.id == FilmFilterCatalog.tungsten800T.id })
    }

    private var noirFrame: ShowcaseFrame? {
        showcase.frames.first(where: { $0.preset.id == FilmFilterCatalog.noir400.id })
    }

    var body: some View {
        ZStack {
            ambientBackdrop

            VStack(spacing: 0) {
                topBar

                TabView(selection: $currentPage) {
                    filmStocksSlide
                        .tag(0)

                    compareAndControlsSlide
                        .tag(1)

                    exportAndPrivacySlide
                        .tag(2)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.easeInOut(duration: 0.25), value: currentPage)

                bottomControls
            }
        }
        .onAppear {
            showcase.loadIfNeeded()
        }
    }

    // MARK: - Ambient Backdrop

    private var ambientBackdrop: some View {
        ZStack {
            DarkroomTheme.canvasBackground.ignoresSafeArea()

            RadialGradient(
                colors: [
                    DarkroomTheme.accent.opacity(0.18),
                    DarkroomTheme.accent.opacity(0.04),
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.30),
                startRadius: 20,
                endRadius: 320
            )
            .ignoresSafeArea()
        }
    }

    // MARK: - Top Bar with Skip

    private var topBar: some View {
        HStack {
            HStack(spacing: 8) {
                Circle()
                    .fill(DarkroomTheme.accent)
                    .frame(width: 7, height: 7)

                Text("AmberRoll")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(DarkroomTheme.textPrimary)

                Text("0\(currentPage + 1) / 0\(totalPages)")
                    .font(DarkroomTheme.monoBadgeFont)
                    .foregroundStyle(DarkroomTheme.textSecondary)
                    .padding(.leading, 4)
            }

            Spacer()

            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onFinish()
            } label: {
                Text("Skip")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(DarkroomTheme.textSecondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(
                        Capsule(style: .continuous)
                            .fill(DarkroomTheme.surfaceElevated)
                            .overlay {
                                Capsule(style: .continuous)
                                    .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                            }
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Skip onboarding guide")
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    // MARK: - Slide 1: Film Stocks

    private var filmStocksSlide: some View {
        VStack(spacing: 28) {
            Spacer(minLength: 8)

            ZStack {
                if let tungsten = tungstenFrame {
                    fannedFilmCard(frame: tungsten)
                        .rotationEffect(.degrees(-10))
                        .offset(x: -58, y: 14)
                        .scaleEffect(0.88)
                        .opacity(0.92)
                }

                if let noir = noirFrame {
                    fannedFilmCard(frame: noir)
                        .rotationEffect(.degrees(10))
                        .offset(x: 58, y: 14)
                        .scaleEffect(0.88)
                        .opacity(0.92)
                }

                if let sun = sunFrame {
                    fannedFilmCard(frame: sun, isFeatured: true)
                        .shadow(color: DarkroomTheme.accent.opacity(0.24), radius: 24, x: 0, y: 12)
                } else {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(DarkroomTheme.surface)
                        .frame(width: 190, height: 248)
                        .overlay {
                            ProgressView()
                                .tint(DarkroomTheme.accent)
                        }
                }
            }
            .frame(height: 285)

            slideCopy(
                kicker: "STEP 01 · FILM STOCKS",
                title: "Handcrafted Analog Color",
                subtitle: "Explore 10 curated film looks—from warm golden portraits to tungsten cinema halation and rich silver B&W."
            )

            Spacer(minLength: 12)
        }
        .padding(.horizontal, 24)
    }

    private func fannedFilmCard(frame: ShowcaseFrame, isFeatured: Bool = false) -> some View {
        ZStack(alignment: .bottomLeading) {
            Image(uiImage: frame.image)
                .resizable()
                .scaledToFill()
                .frame(width: 186, height: 246)
                .clipped()

            LinearGradient(
                colors: [.clear, .black.opacity(0.76)],
                startPoint: .center,
                endPoint: .bottom
            )
            .frame(height: 76)

            HStack(spacing: 6) {
                Circle()
                    .fill(Color(hex: frame.preset.swatchHex))
                    .frame(width: 6, height: 6)
                Text(frame.preset.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(DarkroomTheme.textPrimary)
                Spacer()
                Text(frame.preset.codeBadge)
                    .font(DarkroomTheme.monoBadgeFont)
                    .foregroundStyle(DarkroomTheme.accent)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    isFeatured ? DarkroomTheme.accent.opacity(0.7) : Color.white.opacity(0.14),
                    lineWidth: isFeatured ? 1.5 : 1
                )
        }
    }

    // MARK: - Slide 2: Interactive Hold-to-Compare & Controls

    private var compareAndControlsSlide: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 8)

            VStack(spacing: 14) {
                ZStack(alignment: .top) {
                    Group {
                        if let shown = (isComparingSlideTwo ? showcase.originalImage : sunFrame?.image) ?? showcase.originalImage {
                            Image(uiImage: shown)
                                .resizable()
                                .scaledToFill()
                        } else {
                            DarkroomTheme.surface
                        }
                    }
                    .frame(width: 224, height: 224)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(
                                isComparingSlideTwo ? Color.white.opacity(0.35) : DarkroomTheme.accent.opacity(0.55),
                                lineWidth: 1.5
                            )
                    }
                    .shadow(color: .black.opacity(0.45), radius: 18, x: 0, y: 10)
                    .contentShape(Rectangle())
                    .onLongPressGesture(minimumDuration: 60, pressing: { pressing in
                        if pressing != isComparingSlideTwo {
                            isComparingSlideTwo = pressing
                            if pressing {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            }
                        }
                    }, perform: {})

                    HStack(spacing: 6) {
                        Circle()
                            .fill(isComparingSlideTwo ? DarkroomTheme.textPrimary : DarkroomTheme.accent)
                            .frame(width: 6, height: 6)
                        Text(isComparingSlideTwo ? "ORIGINAL" : "HOLD TO COMPARE")
                            .font(DarkroomTheme.monoBadgeFont)
                            .foregroundStyle(DarkroomTheme.textPrimary)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.black.opacity(0.75))
                            .overlay {
                                Capsule(style: .continuous)
                                    .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                            }
                    )
                    .padding(.top, 12)
                    .allowsHitTesting(false)
                }

                // Miniature darkroom tool preview chips
                HStack(spacing: 8) {
                    toolChip(icon: "dial.medium", title: "Strength")
                    toolChip(icon: "sun.max", title: "Exposure")
                    toolChip(icon: "thermometer.medium", title: "Warmth")
                    toolChip(icon: "sparkles", title: "Grain")
                }
            }
            .frame(height: 285)

            slideCopy(
                kicker: "STEP 02 · DARKROOM CONTROLS",
                title: "Hold to Compare, Dial It In",
                subtitle: "Blend filter strength, fine-tune warmth or silver grain, and press-and-hold the photo above—or in the editor—to inspect the original."
            )

            Spacer(minLength: 12)
        }
        .padding(.horizontal, 24)
    }

    private func toolChip(icon: String, title: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(DarkroomTheme.accent)
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(DarkroomTheme.textPrimary)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(
            Capsule(style: .continuous)
                .fill(DarkroomTheme.surface)
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                }
        )
    }

    // MARK: - Slide 3: Full-Resolution & Private

    private var exportAndPrivacySlide: some View {
        VStack(spacing: 28) {
            Spacer(minLength: 8)

            VStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(DarkroomTheme.accentSoft)
                        .frame(width: 108, height: 108)
                        .overlay {
                            Circle()
                                .strokeBorder(DarkroomTheme.accent.opacity(0.35), lineWidth: 1)
                        }

                    Image(systemName: "camera.aperture")
                        .font(.system(size: 42, weight: .light))
                        .foregroundStyle(DarkroomTheme.accent)
                }
                .padding(.bottom, 6)

                VStack(spacing: 10) {
                    specRow(
                        icon: "arrow.up.left.and.arrow.down.right",
                        title: "Full Native Resolution",
                        detail: "Exports every megapixel with EXIF orientation intact"
                    )
                    specRow(
                        icon: "bolt.fill",
                        title: "Metal GPU Acceleration",
                        detail: "Instant previews with resolution-matched grain"
                    )
                    specRow(
                        icon: "lock.shield.fill",
                        title: "100% On-Device & Private",
                        detail: "Your photos never leave your iPhone"
                    )
                }
            }
            .frame(height: 285)

            slideCopy(
                kicker: "STEP 03 · SAVE & SHARE",
                title: "Full-Res. Always Private.",
                subtitle: "Save straight to your Photo Library in one tap or share anywhere—no accounts, no uploads, no clutter."
            )

            Spacer(minLength: 12)
        }
        .padding(.horizontal, 24)
    }

    private func specRow(icon: String, title: String, detail: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(DarkroomTheme.accent)
                .frame(width: 34, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(DarkroomTheme.accentSoft)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DarkroomTheme.textPrimary)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(DarkroomTheme.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(DarkroomTheme.surface)
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                }
        )
    }

    // MARK: - Shared Copy & Bottom Controls

    private func slideCopy(kicker: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 10) {
            Text(kicker)
                .font(DarkroomTheme.monoBadgeFont)
                .tracking(1.1)
                .foregroundStyle(DarkroomTheme.accent)

            Text(title)
                .font(.system(size: 27, weight: .bold))
                .tracking(-0.4)
                .foregroundStyle(DarkroomTheme.textPrimary)
                .multilineTextAlignment(.center)

            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(DarkroomTheme.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
        }
    }

    private var bottomControls: some View {
        VStack(spacing: 18) {
            // Custom pill page indicator
            HStack(spacing: 7) {
                ForEach(0..<totalPages, id: \.self) { index in
                    Capsule(style: .continuous)
                        .fill(index == currentPage ? DarkroomTheme.accent : Color.white.opacity(0.22))
                        .frame(width: index == currentPage ? 24 : 7, height: 6)
                        .animation(.spring(response: 0.28, dampingFraction: 0.8), value: currentPage)
                }
            }

            Button {
                if currentPage < totalPages - 1 {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.easeInOut(duration: 0.26)) {
                        currentPage += 1
                    }
                } else {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    onFinish()
                }
            } label: {
                HStack(spacing: 8) {
                    Text(currentPage == totalPages - 1 ? "Start Editing" : "Continue")
                        .font(.system(size: 16, weight: .semibold))
                    Image(systemName: currentPage == totalPages - 1 ? "sparkles" : "arrow.right")
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundStyle(DarkroomTheme.accentForeground)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(hex: 0xF3BE56),
                                    DarkroomTheme.accent
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .shadow(color: DarkroomTheme.accent.opacity(0.26), radius: 14, x: 0, y: 6)
                )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 20)
        }
        .padding(.bottom, 22)
    }
}

#Preview {
    OnboardingGuideView(onFinish: {})
        .preferredColorScheme(.dark)
}
