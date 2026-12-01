import SwiftUI
import UIKit

struct FilterStripView: View {
    let presets: [FilmFilterPreset]
    let selectedPreset: FilmFilterPreset
    let selectedCategory: FilmCategory
    let thumbnailProvider: (FilmFilterPreset) -> UIImage?
    let onSelectCategory: (FilmCategory) -> Void
    let onSelectPreset: (FilmFilterPreset) -> Void

    var body: some View {
        VStack(spacing: 12) {
            Divider()
                .overlay(DarkroomTheme.border)

            categoryBar
                .padding(.top, 2)

            activePresetReadout

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(presets) { preset in
                            FilmPresetCard(
                                preset: preset,
                                thumbnail: thumbnailProvider(preset),
                                isSelected: preset == selectedPreset
                            ) {
                                triggerSelectionHaptic()
                                onSelectPreset(preset)
                                withAnimation(.easeOut(duration: 0.22)) {
                                    proxy.scrollTo(preset.id, anchor: .center)
                                }
                            }
                            .id(preset.id)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 2)
                }
                .onChange(of: selectedCategory) { _, _ in
                    if let firstID = presets.first?.id {
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo(selectedPreset.matches(selectedCategory) ? selectedPreset.id : firstID, anchor: .center)
                        }
                    }
                }
            }
            .padding(.bottom, 12)
        }
        .background(DarkroomTheme.surface.ignoresSafeArea(edges: .bottom))
    }

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(FilmCategory.allCases) { category in
                    let isActive = category == selectedCategory
                    Button {
                        triggerSelectionHaptic()
                        withAnimation(.easeInOut(duration: 0.16)) {
                            onSelectCategory(category)
                        }
                    } label: {
                        Text(category.displayName)
                            .font(.system(size: 12, weight: isActive ? .semibold : .medium))
                            .foregroundStyle(isActive ? DarkroomTheme.accent : DarkroomTheme.textSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(isActive ? DarkroomTheme.accentSoft : DarkroomTheme.surfaceElevated)
                                    .overlay {
                                        Capsule(style: .continuous)
                                            .strokeBorder(
                                                isActive ? DarkroomTheme.accent.opacity(0.45) : DarkroomTheme.border,
                                                lineWidth: 1
                                            )
                                    }
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private var activePresetReadout: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Color(hex: selectedPreset.swatchHex))
                .frame(width: 7, height: 7)

            Text("\(selectedPreset.brandLine) · \(selectedPreset.name.uppercased())")
                .font(DarkroomTheme.monoBadgeFont)
                .foregroundStyle(DarkroomTheme.textPrimary)

            Spacer(minLength: 8)

            Text(selectedPreset.subtitle)
                .font(.caption)
                .foregroundStyle(DarkroomTheme.textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
    }

    private func triggerSelectionHaptic() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }
}

private struct FilmPresetCard: View {
    let preset: FilmFilterPreset
    let thumbnail: UIImage?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    Group {
                        if let thumbnail {
                            Image(uiImage: thumbnail)
                                .resizable()
                                .scaledToFill()
                        } else {
                            DarkroomTheme.surfaceElevated
                        }
                    }
                    .frame(width: 72, height: 80)
                    .clipped()
                    .overlay(alignment: .bottom) {
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.45)],
                            startPoint: .center,
                            endPoint: .bottom
                        )
                        .frame(height: 26)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(
                                isSelected ? DarkroomTheme.accent : DarkroomTheme.border,
                                lineWidth: isSelected ? 2 : 1
                            )
                    }

                    Text(preset.codeBadge)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(isSelected ? DarkroomTheme.accentForeground : DarkroomTheme.textPrimary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isSelected ? DarkroomTheme.accent : Color.black.opacity(0.62))
                        )
                        .padding(5)
                }

                HStack(spacing: 4) {
                    Circle()
                        .fill(Color(hex: preset.swatchHex))
                        .frame(width: 5, height: 5)

                    Text(preset.name)
                        .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? DarkroomTheme.accent : DarkroomTheme.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: 76)
            }
            .scaleEffect(isSelected ? 1.02 : 1.0)
            .animation(.easeOut(duration: 0.14), value: isSelected)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(preset.brandLine) \(preset.name)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
