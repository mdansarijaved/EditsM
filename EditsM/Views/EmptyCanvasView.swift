import PhotosUI
import SwiftUI

struct EmptyCanvasView: View {
    @Binding var selectedPickerItem: PhotosPickerItem?
    let isLoading: Bool

    var body: some View {
        VStack(spacing: 28) {
            Spacer()

            // Minimalist analog film-frame emblem
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(DarkroomTheme.surface)
                    .frame(width: 112, height: 112)
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                    }

                // Subtle 35mm sprocket accent dots along top & bottom edges
                VStack {
                    sprocketRow
                    Spacer()
                    sprocketRow
                }
                .frame(width: 92, height: 96)

                if isLoading {
                    ProgressView()
                        .tint(DarkroomTheme.accent)
                        .scaleEffect(1.15)
                } else {
                    Image(systemName: "camera.aperture")
                        .font(.system(size: 34, weight: .light))
                        .foregroundStyle(DarkroomTheme.accent)
                }
            }

            VStack(spacing: 8) {
                Text("AmberRoll")
                    .font(.system(size: 24, weight: .semibold, design: .default))
                    .foregroundStyle(DarkroomTheme.textPrimary)

                Text("Import a photo to apply warm golden and\nclassic analog film color styles.")
                    .font(.subheadline)
                    .foregroundStyle(DarkroomTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
            }

            PhotosPicker(
                selection: $selectedPickerItem,
                matching: .images,
                photoLibrary: .shared()
            ) {
                HStack(spacing: 8) {
                    Image(systemName: "photo.badge.plus")
                        .font(.system(size: 16, weight: .semibold))
                    Text(isLoading ? "Loading Photo…" : "Choose Photo")
                        .font(.system(size: 16, weight: .semibold))
                }
                .foregroundStyle(DarkroomTheme.accentForeground)
                .padding(.horizontal, 26)
                .padding(.vertical, 14)
                .background(
                    Capsule(style: .continuous)
                        .fill(DarkroomTheme.accent)
                )
            }
            .disabled(isLoading)
            .buttonStyle(.plain)

            HStack(spacing: 10) {
                filmTag("PORTRAIT 400")
                filmTag("SUN 200")
                filmTag("NOIR 400")
            }
            .padding(.top, 4)

            Spacer()
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var sprocketRow: some View {
        HStack(spacing: 10) {
            ForEach(0..<5, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(Color.white.opacity(0.14))
                    .frame(width: 8, height: 4)
            }
        }
    }

    private func filmTag(_ label: String) -> some View {
        Text(label)
            .font(DarkroomTheme.monoBadgeFont)
            .foregroundStyle(DarkroomTheme.textSecondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                Capsule(style: .continuous)
                    .fill(DarkroomTheme.surface)
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(DarkroomTheme.border, lineWidth: 1)
                    }
            )
    }
}

#Preview {
    EmptyCanvasView(selectedPickerItem: .constant(nil), isLoading: false)
        .background(DarkroomTheme.canvasBackground)
        .preferredColorScheme(.dark)
}
