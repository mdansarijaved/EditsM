import PhotosUI
import SwiftUI
import UIKit

struct EditorView: View {
    @Environment(\.openURL) private var openURL
    @State private var viewModel = PhotoEditorViewModel()
    var onShowGuide: (() -> Void)? = nil

    var body: some View {
        Group {
            if viewModel.hasMedia {
                VStack(spacing: 0) {
                    topBar

                    Divider()
                        .overlay(DarkroomTheme.border)

                    ZStack(alignment: .top) {
                        if let loadedVideo = viewModel.loadedVideo,
                           let player = viewModel.videoPlayer {
                            VideoCanvasPreviewView(
                                player: player,
                                video: loadedVideo,
                                activeStatusLabel: viewModel.canvasStatusBadge,
                                hasActiveEdits: viewModel.hasActiveEdits,
                                isPlaying: viewModel.isPlayingVideo,
                                isMuted: viewModel.isVideoMuted,
                                isLoading: viewModel.isLoadingPhoto,
                                onTogglePlay: { viewModel.toggleVideoPlayback() },
                                onToggleMute: { viewModel.toggleVideoMute() },
                                onSetComparingOriginal: { viewModel.setVideoComparingOriginal($0) }
                            )
                        } else if let loadedPhoto = viewModel.loadedPhoto,
                                  let previewImage = viewModel.displayedPreviewImage {
                            CanvasPreviewView(
                                image: previewImage,
                                originalImage: loadedPhoto.displayOriginalPreviewImage,
                                dimensionsLabel: loadedPhoto.formattedDimensions,
                                activeStatusLabel: viewModel.canvasStatusBadge,
                                hasActiveEdits: viewModel.hasActiveEdits,
                                isLoading: viewModel.isLoadingPhoto
                            )
                        }

                        if let toast = viewModel.toastBanner {
                            toastBannerView(toast)
                                .padding(.top, 14)
                                .transition(.move(edge: .top).combined(with: .opacity))
                                .allowsHitTesting(false)
                        }

                        if let progress = viewModel.videoExportProgress {
                            videoExportOverlay(progress: progress)
                                .transition(.opacity)
                        }
                    }

                    editorControlDeck
                }
                .background(DarkroomTheme.canvasBackground.ignoresSafeArea())
            } else {
                EmptyCanvasView(
                    selectedPickerItem: $viewModel.selectedPickerItem,
                    isLoading: viewModel.isLoadingPhoto,
                    onShowGuide: onShowGuide,
                    onTrySample: { preset in
                        viewModel.loadSamplePhoto(startingPreset: preset)
                    }
                )
            }
        }
        .sheet(
            item: $viewModel.activeShareItem,
            onDismiss: {
                viewModel.handleShareDismissed()
            }
        ) { item in
            ShareSheetView(fileURL: item.url) { completed in
                viewModel.handleShareDismissed(completed: completed)
            }
            .presentationDetents([.medium, .large])
            .ignoresSafeArea()
        }
        .alert(
            "Unable to Complete Action",
            isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { isPresented in
                    if !isPresented {
                        viewModel.dismissError()
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {
                viewModel.dismissError()
            }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
        .alert("Photo Library Access Needed", isPresented: $viewModel.showPhotoPermissionAlert) {
            Button("Open Settings") {
                if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                    openURL(settingsURL)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Allow AmberRoll to add photos in Settings so you can save your edited film images.")
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: 8) {
            if viewModel.hasMedia {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        viewModel.clearMedia()
                    }
                } label: {
                    topBarCircleIcon("xmark", foreground: DarkroomTheme.textSecondary)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isExporting)
                .accessibilityLabel("Close media")

                PhotosPicker(
                    selection: $viewModel.selectedPickerItem,
                    matching: .any(of: [.images, .videos]),
                    preferredItemEncoding: .current,
                    photoLibrary: .shared()
                ) {
                    topBarCircleIcon("photo.badge.plus", foreground: DarkroomTheme.textPrimary)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isExporting)
                .accessibilityLabel("Choose another photo or video")
            } else if onShowGuide != nil {
                Color.clear
                    .frame(width: 32, height: 32)
            }

            Spacer(minLength: 4)

            Text("AmberRoll")
                .font(.system(size: 16, weight: .semibold, design: .default))
                .tracking(0.4)
                .foregroundStyle(DarkroomTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer(minLength: 4)

            if viewModel.hasMedia {
                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    withAnimation(.easeInOut(duration: 0.18)) {
                        viewModel.resetEdits()
                    }
                } label: {
                    topBarCircleIcon(
                        "arrow.counterclockwise",
                        foreground: viewModel.hasActiveEdits
                            ? DarkroomTheme.accent
                            : DarkroomTheme.textSecondary.opacity(0.4),
                        highlighted: viewModel.hasActiveEdits
                    )
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.hasActiveEdits || viewModel.isExporting)
                .accessibilityLabel("Reset edits")

                Button {
                    Task {
                        await viewModel.prepareShareExport()
                    }
                } label: {
                    topBarCircleIcon("square.and.arrow.up", foreground: DarkroomTheme.textPrimary)
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isExporting)
                .accessibilityLabel("Share edited photo")

                Button {
                    Task {
                        await viewModel.saveToPhotoLibrary()
                    }
                } label: {
                    HStack(spacing: 5) {
                        if viewModel.isExporting {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(DarkroomTheme.accentForeground)
                        } else {
                            Image(systemName: "square.and.arrow.down")
                                .font(.system(size: 12, weight: .bold))
                        }
                        Text("Save")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(DarkroomTheme.accentForeground)
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(
                        Capsule(style: .continuous)
                            .fill(DarkroomTheme.accent)
                    )
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isExporting)
                .accessibilityLabel("Save edited photo to Photo Library")
            } else if let onShowGuide {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    onShowGuide()
                } label: {
                    topBarCircleIcon("questionmark", foreground: DarkroomTheme.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open quick guide")
            }
        }
        .frame(height: 36)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(DarkroomTheme.surface)
    }

    private func topBarCircleIcon(
        _ systemName: String,
        foreground: Color,
        highlighted: Bool = false
    ) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(foreground)
            .frame(width: 32, height: 32)
            .background(
                Circle()
                    .fill(highlighted ? DarkroomTheme.accentSoft : DarkroomTheme.surfaceElevated)
                    .overlay {
                        Circle()
                            .strokeBorder(
                                highlighted ? DarkroomTheme.accent.opacity(0.35) : DarkroomTheme.border,
                                lineWidth: 1
                            )
                    }
            )
    }

    private func toastBannerView(_ toast: ToastBanner) -> some View {
        HStack(spacing: 8) {
            Image(systemName: toast.systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(DarkroomTheme.accent)

            Text(toast.message)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(DarkroomTheme.textPrimary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(
            Capsule(style: .continuous)
                .fill(DarkroomTheme.surfaceElevated.opacity(0.96))
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(DarkroomTheme.accent.opacity(0.35), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.4), radius: 12, x: 0, y: 6)
        )
    }

    private func videoExportOverlay(progress: Double) -> some View {
        let percent = Int((progress * 100).rounded())

        return ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                HStack(spacing: 8) {
                    Image(systemName: "film")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(DarkroomTheme.accent)

                    Text("DEVELOPING VIDEO")
                        .font(DarkroomTheme.monoBadgeFont)
                        .tracking(0.9)
                        .foregroundStyle(DarkroomTheme.textPrimary)

                    Spacer()

                    Text("\(percent)%")
                        .font(DarkroomTheme.monoBadgeFont)
                        .foregroundStyle(DarkroomTheme.accent)
                }

                ProgressView(value: progress, total: 1.0)
                    .tint(DarkroomTheme.accent)

                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    viewModel.cancelExport()
                } label: {
                    Text("Cancel")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(DarkroomTheme.textSecondary)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 7)
                        .background(
                            Capsule(style: .continuous)
                                .fill(DarkroomTheme.surface)
                                .overlay {
                                    Capsule(style: .continuous)
                                        .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                                }
                        )
                }
                .buttonStyle(.plain)
                .padding(.top, 2)
            }
            .padding(20)
            .frame(width: 268)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(DarkroomTheme.surfaceElevated.opacity(0.98))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.55), radius: 22, x: 0, y: 10)
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Bottom Darkroom Control Deck

    private var editorControlDeck: some View {
        VStack(spacing: 0) {
            Divider()
                .overlay(DarkroomTheme.border)

            if viewModel.activeMode == .filters {
                VStack(spacing: 2) {
                    if !viewModel.selectedPreset.isOriginal {
                        FilterIntensityBar(
                            intensity: $viewModel.adjustments.intensity,
                            onReset: { viewModel.resetIntensity() }
                        )
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    FilterGrainBar(
                        grain: Binding(
                            get: { viewModel.effectiveGrain },
                            set: { viewModel.effectiveGrain = $0 }
                        ),
                        isModified: viewModel.adjustments.hasGrainOverride,
                        onReset: { viewModel.resetGrain() }
                    )
                }
                .padding(.top, 6)

                FilterStripView(
                    presets: viewModel.visiblePresets,
                    selectedPreset: viewModel.selectedPreset,
                    selectedCategory: viewModel.selectedCategory,
                    thumbnailProvider: { viewModel.thumbnailImage(for: $0) },
                    onSelectCategory: { viewModel.selectCategory($0) },
                    onSelectPreset: { viewModel.selectPreset($0) }
                )
            } else {
                AdjustmentsBarView(
                    adjustments: $viewModel.adjustments,
                    selectedTool: $viewModel.selectedAdjustmentTool,
                    onResetTool: { viewModel.resetAdjustment($0) },
                    onResetAllFineTune: { viewModel.resetFineTuneAdjustments() }
                )
            }

            Divider()
                .overlay(DarkroomTheme.border)

            modeSwitcherBar
        }
        .background(DarkroomTheme.surface.ignoresSafeArea(edges: .bottom))
        .animation(.easeInOut(duration: 0.18), value: viewModel.activeMode)
        .animation(.easeInOut(duration: 0.18), value: viewModel.selectedPreset.isOriginal)
    }

    private var modeSwitcherBar: some View {
        HStack(spacing: 12) {
            ForEach(EditorMode.allCases) { mode in
                let isSelected = viewModel.activeMode == mode
                let hasIndicator = mode == .filters
                    ? ((!viewModel.selectedPreset.isOriginal && viewModel.adjustments.intensity > 0.001)
                        || viewModel.adjustments.hasGrainOverride)
                    : viewModel.adjustments.hasToneAdjustments

                Button {
                    guard !isSelected else { return }
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.easeInOut(duration: 0.16)) {
                        viewModel.activeMode = mode
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: mode.systemImage)
                            .font(.system(size: 13, weight: .semibold))
                        Text(mode.title)
                            .font(.subheadline.weight(isSelected ? .semibold : .medium))
                        if hasIndicator {
                            Circle()
                                .fill(DarkroomTheme.accent)
                                .frame(width: 5, height: 5)
                        }
                    }
                    .foregroundStyle(isSelected ? DarkroomTheme.textPrimary : DarkroomTheme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(
                        Capsule(style: .continuous)
                            .fill(isSelected ? DarkroomTheme.surfaceElevated : .clear)
                            .overlay {
                                if isSelected {
                                    Capsule(style: .continuous)
                                        .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                                }
                            }
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

#Preview {
    EditorView()
        .preferredColorScheme(.dark)
}
