//
//  ClassicHUD.swift
//  by Danny Stewart (2026)
//  MIT License
//  https://github.com/dannystewart/volumeHUD
//

import SwiftUI

struct ClassicHUDView: View {
    let hudType: HUDType
    let value: Float
    let isMuted: Bool

    @Environment(\.hudScale) private var scale

    private var hudSize: CGFloat { 200 * scale }
    private var iconSize: CGFloat { 80 * scale }

    var body: some View {
        VStack(spacing: 0) {
            VStack { // Icon section
                Spacer()
                    .frame(height: 56 * scale)
                HUDIconView(hudType: hudType, value: value, isMuted: isMuted)
                    .font(.system(size: iconSize, weight: .medium))
                    .foregroundStyle(.primary.opacity(0.7))
                Spacer()
            }
            .frame(height: 100 * scale)

            VStack { // Value bar section
                Spacer()
                    .frame(height: 40 * scale)
                HStack(spacing: 2 * scale) {
                    Spacer()
                        .frame(width: 20 * scale)
                    ForEach(0 ..< 16, id: \.self) { index in
                        barView(for: index)
                    }
                    Spacer()
                        .frame(width: 20 * scale)
                }
            }
            .frame(height: 80 * scale)
        }
        .frame(width: hudSize, height: hudSize)
        .background(
            RoundedRectangle(cornerRadius: 16 * scale)
                .fill(.regularMaterial),
        )
    }

    @ViewBuilder
    private func barView(for index: Int) -> some View {
        let barWidth: CGFloat = 7.5 * scale
        let barHeight: CGFloat = 7.5 * scale

        if hudType == .volume, isMuted {
            // Show all bars dimmed when muted
            Rectangle()
                .fill(.primary.opacity(0.2))
                .frame(width: barWidth, height: barHeight)
        } else {
            // Each of the 16 bars represents 1/16th of the total range. Support 1/64th increments
            // by filling each bar horizontally in quarters.
            let barStart = Float(index) / 16.0
            let barEnd = Float(index + 1) / 16.0

            if value >= barEnd {
                // Fully filled bar
                Rectangle()
                    .fill(.primary.opacity(0.7))
                    .frame(width: barWidth, height: barHeight)
            } else if value > barStart {
                // Partially filled bar - calculate fill percentage
                let positionInBar = (value - barStart) / (barEnd - barStart)

                // Quantize to 1/4 steps (0.25, 0.5, 0.75)
                let quarterStep = round(positionInBar * 4.0) / 4.0
                let fillWidth = barWidth * CGFloat(quarterStep)

                // Show partial fill with overlay
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(.primary.opacity(0.2))
                        .frame(width: barWidth, height: barHeight)

                    Rectangle()
                        .fill(.primary.opacity(0.7))
                        .frame(width: fillWidth, height: barHeight)
                }
                .frame(width: barWidth, height: barHeight)
            } else {
                // Empty bar
                Rectangle()
                    .fill(.primary.opacity(0.2))
                    .frame(width: barWidth, height: barHeight)
            }
        }
    }
}
