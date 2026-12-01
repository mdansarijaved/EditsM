import AVFoundation
import CoreGraphics
import SwiftUI
import UIKit

struct VideoCanvasPreviewView: View {
    let player: AVPlayer
    let video: LoadedVideo
    let activeStatusLabel: String?
    let hasActiveEdits: Bool
    let isPlaying: Bool
    let isMuted: Bool
    let isLoading: Bool
    let onTogglePlay: () -> Void
    let onToggleMute: () -> Void
    let onSetComparingOriginal: (Bool) -> Void

    @State private var isComparingOriginal = false

    var body: some View {
        ZStack {
            VideoPlayerLayerView(player: player)
                .aspectRatio(video.orientedPixelSize, contentMode: .fit)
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
                            onSetComparingOriginal(true)
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        }
                        .onEnded { _ in
                            if isComparingOriginal {
                                isComparingOriginal = false
                                onSetComparingOriginal(false)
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
            HStack(spacing: 8) {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    onTogglePlay()
                } label: {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(DarkroomTheme.textPrimary)
                        .frame(width: 30, height: 28)
                        .background(
                            Capsule(style: .continuous)
                                .fill(DarkroomTheme.surface.opacity(0.88))
                                .overlay {
                                    Capsule(style: .continuous)
                                        .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                                }
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isPlaying ? "Pause video" : "Play video")

                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    onToggleMute()
                } label: {
                    Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(isMuted ? DarkroomTheme.textSecondary : DarkroomTheme.textPrimary)
                        .frame(width: 30, height: 28)
                        .background(
                            Capsule(style: .continuous)
                                .fill(DarkroomTheme.surface.opacity(0.88))
                                .overlay {
                                    Capsule(style: .continuous)
                                        .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                                }
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isMuted ? "Unmute video" : "Mute video")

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
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Text("\(video.formattedDuration) · \(video.formattedDimensions)")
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
                    .lineLimit(1)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 10)
        }
        .animation(.easeOut(duration: 0.14), value: isComparingOriginal)
        .onChange(of: hasActiveEdits) { _, isActive in
            if !isActive && isComparingOriginal {
                isComparingOriginal = false
                onSetComparingOriginal(false)
            }
        }
        .onDisappear {
            if isComparingOriginal {
                isComparingOriginal = false
                onSetComparingOriginal(false)
            }
        }
    }
}

private struct VideoPlayerLayerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerLayerContainerView {
        let view = PlayerLayerContainerView()
        view.backgroundColor = .clear
        view.playerLayer.videoGravity = .resizeAspect
        view.playerLayer.player = player
        return view
    }

    func updateUIView(_ uiView: PlayerLayerContainerView, context: Context) {
        if uiView.playerLayer.player !== player {
            uiView.playerLayer.player = player
        }
    }
}

private final class PlayerLayerContainerView: UIView {
    override class var layerClass: AnyClass {
        AVPlayerLayer.self
    }

    var playerLayer: AVPlayerLayer {
        layer as! AVPlayerLayer
    }
}
