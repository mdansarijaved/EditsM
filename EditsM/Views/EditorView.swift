import PhotosUI
import SwiftUI
import UIKit

struct EditorView: View {
    @State private var viewModel = PhotoEditorViewModel()

    var body: some View {
        VStack(spacing: 0) {
            topBar

            Divider()
                .overlay(DarkroomTheme.border)

            if let loadedPhoto = viewModel.loadedPhoto,
               let previewImage = viewModel.displayedPreviewImage {
                CanvasPreviewView(
                    image: previewImage,
                    originalImage: loadedPhoto.previewImage,
                    dimensionsLabel: loadedPhoto.formattedDimensions,
                    activeStatusLabel: viewModel.canvasStatusBadge,
                    hasActiveEdits: viewModel.hasActiveEdits,
                    isLoading: viewModel.isLoadingPhoto
                )

                editorControlDeck
            } else {
                EmptyCanvasView(
                    selectedPickerItem: $viewModel.selectedPickerItem,
                    isLoading: viewModel.isLoadingPhoto
                )
            }
        }
        .background(DarkroomTheme.canvasBackground.ignoresSafeArea())
        .alert(
            "Unable to Load Photo",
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
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: 10) {
            if viewModel.hasPhoto {
                HStack(spacing: 8) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            viewModel.clearPhoto()
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(DarkroomTheme.textSecondary)
                            .frame(width: 32, height: 32)
                            .background(
                                Circle()
                                    .fill(DarkroomTheme.surfaceElevated)
                                    .overlay {
                                        Circle()
                                            .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                                    }
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close photo")

                    PhotosPicker(
                        selection: $viewModel.selectedPickerItem,
                        matching: .images,
                        photoLibrary: .shared()
                    ) {
                        HStack(spacing: 5) {
                            Image(systemName: "photo.on.rectangle.angled")
                                .font(.system(size: 13, weight: .semibold))
                            Text("Photos")
                                .font(.subheadline.weight(.medium))
                        }
                        .foregroundStyle(DarkroomTheme.textPrimary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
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
                }
            } else {
                Color.clear
                    .frame(width: 96, height: 32)
            }

            Spacer()

            HStack(spacing: 6) {
                Circle()
                    .fill(DarkroomTheme.accent)
                    .frame(width: 7, height: 7)
                Text("EditsM")
                    .font(.system(size: 16, weight: .semibold, design: .default))
                    .tracking(0.4)
                    .foregroundStyle(DarkroomTheme.textPrimary)
            }

            Spacer()

            if viewModel.hasPhoto {
                HStack(spacing: 8) {
                    Button {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        withAnimation(.easeInOut(duration: 0.18)) {
                            viewModel.resetEdits()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 12, weight: .semibold))
                            Text("Reset")
                                .font(.subheadline.weight(.medium))
                        }
                        .foregroundStyle(
                            viewModel.hasActiveEdits ? DarkroomTheme.accent : DarkroomTheme.textSecondary.opacity(0.45)
                        )
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(
                            Capsule(style: .continuous)
                                .fill(viewModel.hasActiveEdits ? DarkroomTheme.accentSoft : DarkroomTheme.surfaceElevated.opacity(0.5))
                                .overlay {
                                    Capsule(style: .continuous)
                                        .strokeBorder(
                                            viewModel.hasActiveEdits ? DarkroomTheme.accent.opacity(0.35) : DarkroomTheme.border,
                                            lineWidth: 1
                                        )
                                }
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(!viewModel.hasActiveEdits)
                }
                .frame(minWidth: 96, alignment: .trailing)
            } else {
                Color.clear
                    .frame(width: 96, height: 32)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(DarkroomTheme.surface)
    }

    // MARK: - Bottom Darkroom Control Deck

    private var editorControlDeck: some View {
        VStack(spacing: 0) {
            Divider()
                .overlay(DarkroomTheme.border)

            if viewModel.activeMode == .filters {
                if !viewModel.selectedPreset.isOriginal {
                    FilterIntensityBar(
                        intensity: $viewModel.adjustments.intensity,
                        onReset: { viewModel.resetIntensity() }
                    )
                    .padding(.top, 6)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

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
                    ? (!viewModel.selectedPreset.isOriginal && viewModel.adjustments.intensity > 0.001)
                    : viewModel.adjustments.hasUserAdjustments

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
