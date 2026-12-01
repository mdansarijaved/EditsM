import PhotosUI
import SwiftUI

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
                    dimensionsLabel: loadedPhoto.formattedDimensions,
                    isLoading: viewModel.isLoadingPhoto
                )

                bottomDeck(for: loadedPhoto)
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

    private var topBar: some View {
        HStack(spacing: 12) {
            if viewModel.hasPhoto {
                PhotosPicker(
                    selection: $viewModel.selectedPickerItem,
                    matching: .images,
                    photoLibrary: .shared()
                ) {
                    HStack(spacing: 6) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Photos")
                            .font(.subheadline.weight(.medium))
                    }
                    .foregroundStyle(DarkroomTheme.textPrimary)
                    .padding(.horizontal, 12)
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
            } else {
                Color.clear
                    .frame(width: 84, height: 32)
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
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        viewModel.clearPhoto()
                    }
                } label: {
                    Text("Close")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(DarkroomTheme.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                }
                .buttonStyle(.plain)
                .frame(minWidth: 84, alignment: .trailing)
            } else {
                Color.clear
                    .frame(width: 84, height: 32)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(DarkroomTheme.surface)
    }

    private func bottomDeck(for photo: LoadedPhoto) -> some View {
        VStack(spacing: 10) {
            Divider()
                .overlay(DarkroomTheme.border)

            HStack {
                HStack(spacing: 8) {
                    Text("ORIGINAL")
                        .font(DarkroomTheme.monoBadgeFont)
                        .foregroundStyle(DarkroomTheme.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule(style: .continuous)
                                .fill(DarkroomTheme.accentSoft)
                        )

                    Text("Photo ready for film filters")
                        .font(.footnote)
                        .foregroundStyle(DarkroomTheme.textSecondary)
                }

                Spacer()

                Text(photo.formattedDimensions)
                    .font(DarkroomTheme.monoCaptionFont)
                    .foregroundStyle(DarkroomTheme.textSecondary)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
        }
        .background(DarkroomTheme.surface.ignoresSafeArea(edges: .bottom))
    }
}

#Preview {
    EditorView()
        .preferredColorScheme(.dark)
}
