import SwiftUI
import UIKit

/// Compact inline intensity bar displayed above the filmstrip whenever a film preset is active.
struct FilterIntensityBar: View {
    @Binding var intensity: Double
    let onReset: () -> Void

    private var percentText: String {
        "\(Int((intensity * 100).rounded()))%"
    }

    private var isModified: Bool {
        abs(intensity - 1.0) > 0.005
    }

    var body: some View {
        HStack(spacing: 12) {
            Text("STRENGTH")
                .font(DarkroomTheme.monoBadgeFont)
                .foregroundStyle(DarkroomTheme.textSecondary)
                .frame(width: 64, alignment: .leading)

            Slider(value: $intensity, in: 0...1)
                .tint(DarkroomTheme.accent)

            Button {
                guard isModified else { return }
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onReset()
            } label: {
                Text(percentText)
                    .font(DarkroomTheme.monoBadgeFont)
                    .foregroundStyle(isModified ? DarkroomTheme.accent : DarkroomTheme.textPrimary)
                    .frame(width: 42, alignment: .trailing)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Filter strength \(percentText)")
            .accessibilityHint("Tap to reset strength to 100 percent")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 2)
    }
}

/// Compact inline film grain slider positioned right below the strength bar in the main Filters panel.
struct FilterGrainBar: View {
    @Binding var grain: Double
    let isModified: Bool
    let onReset: () -> Void

    private var percentText: String {
        "\(Int((grain * 100).rounded()))%"
    }

    var body: some View {
        HStack(spacing: 12) {
            Text("GRAIN")
                .font(DarkroomTheme.monoBadgeFont)
                .foregroundStyle(DarkroomTheme.textSecondary)
                .frame(width: 64, alignment: .leading)

            Slider(value: $grain, in: 0...1)
                .tint(DarkroomTheme.accent)

            Button {
                guard isModified else { return }
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                onReset()
            } label: {
                Text(percentText)
                    .font(DarkroomTheme.monoBadgeFont)
                    .foregroundStyle(isModified ? DarkroomTheme.accent : DarkroomTheme.textPrimary)
                    .frame(width: 42, alignment: .trailing)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Film grain \(percentText)")
            .accessibilityHint("Tap to reset grain to preset default")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 2)
    }
}

/// Minimal darkroom fine-tune panel with tonal controls (Exposure, Contrast, Warmth).
struct AdjustmentsBarView: View {
    @Binding var adjustments: EditAdjustments
    @Binding var selectedTool: AdjustmentTool
    let onResetTool: (AdjustmentTool) -> Void
    let onResetAllFineTune: () -> Void

    private var toolBinding: Binding<Double> {
        Binding(
            get: { adjustments.value(for: selectedTool) },
            set: { adjustments.setValue($0, for: selectedTool) }
        )
    }

    var body: some View {
        VStack(spacing: 14) {
            // Tool selector row
            HStack(spacing: 8) {
                ForEach(AdjustmentTool.allCases) { tool in
                    let isSelected = tool == selectedTool
                    let isModified = adjustments.isModified(tool)

                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.easeInOut(duration: 0.15)) {
                            selectedTool = tool
                        }
                    } label: {
                        VStack(spacing: 6) {
                            ZStack(alignment: .topTrailing) {
                                Image(systemName: tool.systemImage)
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(isSelected ? DarkroomTheme.accent : DarkroomTheme.textPrimary)
                                    .frame(width: 34, height: 28)

                                if isModified {
                                    Circle()
                                        .fill(DarkroomTheme.accent)
                                        .frame(width: 5, height: 5)
                                        .offset(x: 2, y: 1)
                                }
                            }

                            Text(tool.title)
                                .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? DarkroomTheme.accent : DarkroomTheme.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(isSelected ? DarkroomTheme.accentSoft : DarkroomTheme.surfaceElevated)
                                .overlay {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(
                                            isSelected ? DarkroomTheme.accent.opacity(0.45) : DarkroomTheme.border,
                                            lineWidth: 1
                                        )
                                }
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)

            // Active parameter readout + reset chip
            HStack(spacing: 8) {
                Text(selectedTool.title.uppercased())
                    .font(DarkroomTheme.monoBadgeFont)
                    .foregroundStyle(DarkroomTheme.textSecondary)

                Text(adjustments.formattedValue(for: selectedTool))
                    .font(DarkroomTheme.monoCaptionFont)
                    .foregroundStyle(
                        adjustments.isModified(selectedTool)
                            ? DarkroomTheme.accent
                            : DarkroomTheme.textPrimary
                    )

                Spacer()

                if adjustments.isModified(selectedTool) {
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        onResetTool(selectedTool)
                    } label: {
                        Text("Reset \(selectedTool.title)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(DarkroomTheme.accent)
                    }
                    .buttonStyle(.plain)
                } else if adjustments.hasToneAdjustments {
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        onResetAllFineTune()
                    } label: {
                        Text("Reset Adjustments")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(DarkroomTheme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)

            // Precision slider
            Slider(value: toolBinding, in: selectedTool.range)
                .tint(DarkroomTheme.accent)
                .padding(.horizontal, 16)
                .padding(.bottom, 4)
        }
        .padding(.top, 12)
        .padding(.bottom, 6)
    }
}
