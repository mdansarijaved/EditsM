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

            VStack(spacing: 0) {
                Spacer(minLength: 24)

                filmStripShowcase

                Spacer(minLength: 24)

                actionDock
                    .padding(.bottom, 26)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                    DarkroomTheme.accent.opacity(0.14),
                    DarkroomTheme.accent.opacity(0.04),
                    Color.clear
                ],
                center: UnitPoint(x: 0.5, y: 0.44),
                startRadius: 20,
                endRadius: 320
            )
            .ignoresSafeArea()
        }
        .allowsHitTesting(false)
    }

    // MARK: - Interactive 35mm Filmstrip Hero

    private var filmStripShowcase: some View {
        VStack(spacing: 0) {
            filmEdgeRail(leadingMark: "AMBERROLL 400", trailingMark: "35MM · SAFETY FILM")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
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
                .padding(.horizontal, 20)
                .padding(.vertical, 14)
            }

            filmEdgeRail(leadingMark: "TAP ANY FRAME TO PREVIEW", trailingMark: "14A — 17A")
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
        VStack(spacing: 7) {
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
            .padding(.horizontal, 20)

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
        .padding(.vertical, 8)
    }

    private func filmFrameCard(_ frame: ShowcaseFrame) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(frame.frameNumber)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(DarkroomTheme.accent.opacity(0.85))
                Spacer()
                Text(frame.preset.codeBadge)
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(DarkroomTheme.textSecondary)
            }
            .padding(.horizontal, 2)

            ZStack(alignment: .bottomLeading) {
                Image(uiImage: frame.image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 186, height: 248)
                    .clipped()

                LinearGradient(
                    colors: [.clear, .black.opacity(0.74)],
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
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(DarkroomTheme.accent)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 11)
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            }
        }
        .frame(width: 186)
    }

    private func placeholderFrame(index: Int) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(14 + index)A")
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundStyle(DarkroomTheme.accent.opacity(0.5))

            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(DarkroomTheme.surface)
                .frame(width: 186, height: 248)
                .overlay {
                    ProgressView()
                        .tint(DarkroomTheme.accent)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                }
        }
        .frame(width: 186)
    }

    // MARK: - Bottom Action

    private var actionDock: some View {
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
            .frame(height: 54)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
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
