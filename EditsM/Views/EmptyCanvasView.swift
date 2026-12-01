import PhotosUI
import SwiftUI
import UIKit

struct EmptyCanvasView: View {
    @Binding var selectedPickerItem: PhotosPickerItem?
    let isLoading: Bool
    let onTrySample: (FilmFilterPreset) -> Void

    @State private var showcase = SampleShowcaseProvider.shared

    var body: some View {
        ZStack {
            ambientDarkroomGlow

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 22) {
                    heroHeader
                        .padding(.top, 14)

                    filmStripShowcase

                    capabilityStrip

                    actionDock
                        .padding(.top, 4)
                        .padding(.bottom, 20)
                }
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            showcase.loadIfNeeded()
        }
    }

    // MARK: - Background Atmosphere

    private var ambientDarkroomGlow: some View {
        ZStack {
            DarkroomTheme.canvasBackground

            RadialGradient(
                colors: [
                    DarkroomTheme.accent.opacity(0.16),
                    DarkroomTheme.accent.opacity(0.05),
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.36),
                startRadius: 16,
                endRadius: 300
            )
            .ignoresSafeArea()
        }
        .allowsHitTesting(false)
    }

    // MARK: - Editorial Header

    private var heroHeader: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                Circle()
                    .fill(DarkroomTheme.accent)
                    .frame(width: 6, height: 6)
                Text("35MM ANALOG COLOR LAB")
                    .font(DarkroomTheme.monoBadgeFont)
                    .tracking(1.1)
                    .foregroundStyle(DarkroomTheme.accent)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(
                Capsule(style: .continuous)
                    .fill(DarkroomTheme.accentSoft)
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(DarkroomTheme.accent.opacity(0.32), lineWidth: 1)
                    }
            )

            VStack(spacing: 2) {
                Text("Analog warmth,")
                    .foregroundStyle(DarkroomTheme.textPrimary)
                Text("in one tap.")
                    .foregroundStyle(
                        LinearGradient(
                            colors: [
                                Color(hex: 0xF7D07A),
                                DarkroomTheme.accent
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            }
            .font(.system(size: 32, weight: .bold, design: .default))
            .tracking(-0.6)
            .multilineTextAlignment(.center)

            Text("Turn everyday shots into timeless golden-hour film\nwith real tone curves, grain, and halation.")
                .font(.subheadline)
                .foregroundStyle(DarkroomTheme.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .padding(.horizontal, 24)
        }
    }

    // MARK: - Interactive 35mm Filmstrip Hero

    private var filmStripShowcase: some View {
        VStack(spacing: 0) {
            // Top film border with sprockets & DX markings
            filmEdgeRail(leadingMark: "AMBERROLL 400", trailingMark: "35MM · SAFETY FILM")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    if showcase.frames.isEmpty {
                        ForEach(0..<4, id: \.self) { index in
                            placeholderFrame(index: index)
                        }
                    } else {
                        ForEach(showcase.frames) { frame in
                            Button {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                onTrySample(frame.preset)
                            } label: {
                                filmFrameCard(frame)
                            }
                            .buttonStyle(.plain)
                            .disabled(isLoading)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
            }

            // Bottom film border with sprockets
            filmEdgeRail(leadingMark: "TAP ANY FRAME TO TRY", trailingMark: "14A — 17A")
        }
        .background(Color(red: 0.032, green: 0.032, blue: 0.038))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(DarkroomTheme.border)
                .frame(height: 1)
        }
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(DarkroomTheme.border)
                .frame(height: 1)
        }
    }

    private func filmEdgeRail(leadingMark: String, trailingMark: String) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text(leadingMark)
                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(DarkroomTheme.accent.opacity(0.75))
                Spacer()
                Text(trailingMark)
                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                    .tracking(0.8)
                    .foregroundStyle(DarkroomTheme.textSecondary.opacity(0.65))
            }
            .padding(.horizontal, 18)

            HStack(spacing: 12) {
                ForEach(0..<16, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(Color.white.opacity(0.11))
                        .frame(width: 12, height: 7)
                }
            }
            .frame(maxWidth: .infinity)
            .clipped()
        }
        .padding(.vertical, 7)
    }

    private func filmFrameCard(_ frame: ShowcaseFrame) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(frame.frameNumber)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(DarkroomTheme.accent.opacity(0.85))
                Spacer()
                Text(frame.preset.codeBadge)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(DarkroomTheme.textSecondary)
            }
            .padding(.horizontal, 2)

            ZStack(alignment: .bottomLeading) {
                Image(uiImage: frame.image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 154, height: 196)
                    .clipped()

                LinearGradient(
                    colors: [.clear, .black.opacity(0.72)],
                    startPoint: .center,
                    endPoint: .bottom
                )
                .frame(height: 68)

                HStack(spacing: 6) {
                    Circle()
                        .fill(Color(hex: frame.preset.swatchHex))
                        .frame(width: 6, height: 6)
                    Text(frame.preset.name)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(DarkroomTheme.textPrimary)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(DarkroomTheme.accent)
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 9)
            }
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            }
        }
        .frame(width: 154)
    }

    private func placeholderFrame(index: Int) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("\(14 + index)A")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(DarkroomTheme.accent.opacity(0.5))

            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(DarkroomTheme.surface)
                .frame(width: 154, height: 196)
                .overlay {
                    ProgressView()
                        .tint(DarkroomTheme.accent)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                }
        }
        .frame(width: 154)
    }

    // MARK: - Capability Strip

    private var capabilityStrip: some View {
        HStack(spacing: 14) {
            capabilityItem(icon: "film.stack", label: "10 Film Stocks")
            capabilityDivider
            capabilityItem(icon: "sparkles", label: "Grain & Halation")
            capabilityDivider
            capabilityItem(icon: "lock.shield", label: "100% Private")
        }
        .padding(.horizontal, 18)
    }

    private func capabilityItem(icon: String, label: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(DarkroomTheme.accent)
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(DarkroomTheme.textSecondary)
                .lineLimit(1)
        }
    }

    private var capabilityDivider: some View {
        Circle()
            .fill(DarkroomTheme.textSecondary.opacity(0.35))
            .frame(width: 3, height: 3)
    }

    // MARK: - Bottom Action Dock

    private var actionDock: some View {
        VStack(spacing: 10) {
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
                    Text(isLoading ? "Developing Photo…" : "Choose Photo")
                        .font(.system(size: 16, weight: .semibold))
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
                        .shadow(color: DarkroomTheme.accent.opacity(0.28), radius: 14, x: 0, y: 6)
                )
            }
            .disabled(isLoading)
            .buttonStyle(.plain)

            Button {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onTrySample(FilmFilterCatalog.portrait400)
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(DarkroomTheme.accent)
                    Text("Try a Sample Photo")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(DarkroomTheme.textPrimary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(DarkroomTheme.surface)
                        .overlay {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                        }
                )
            }
            .disabled(isLoading)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 20)
    }
}

#Preview {
    EmptyCanvasView(
        selectedPickerItem: .constant(nil),
        isLoading: false,
        onTrySample: { _ in }
    )
    .background(DarkroomTheme.canvasBackground)
    .preferredColorScheme(.dark)
}
