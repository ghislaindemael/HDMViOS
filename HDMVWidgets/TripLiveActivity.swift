//
//  TripLiveActivity.swift
//  HDMVWidgets
//

import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct TripLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TripActivityAttributes.self) { context in
            TripLockScreenView(state: context.state)
                .activityBackgroundTint(.black.opacity(0.78))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { _ in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    EmptyView()
                }
            } compactLeading: {
                EmptyView()
            } compactTrailing: {
                EmptyView()
            } minimal: {
                EmptyView()
            }
        }
    }
}

private struct TripLockScreenView: View {
    let state: TripActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(state.isStopped ? Color.green.opacity(0.22) : Color.orange.opacity(0.18))
                    .frame(width: 42, height: 42)
                    .overlay(
                        Circle()
                            .strokeBorder(
                                state.isStopped ? Color.green.opacity(0.6) : Color.orange.opacity(0.45),
                                lineWidth: 1.5
                            )
                    )

                if state.isStopped {
                    Image(systemName: "checkmark")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.green)
                        .transition(.scale.combined(with: .opacity))
                } else if let emoji = state.iconEmoji, !emoji.isEmpty {
                    Text(emoji)
                        .font(.title3)
                } else {
                    Image(systemName: state.sfSymbol)
                        .font(.headline)
                        .foregroundStyle(.orange)
                }
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.75), value: state.isStopped)

            VStack(alignment: .leading, spacing: 3) {
                Text(state.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)

                if state.isStopped {
                    Text("Stopped")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.green)
                        .transition(.opacity)
                } else {
                    Text(state.timeStart, style: .timer)
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.orange)
                }
            }
            .animation(.easeInOut(duration: 0.25), value: state.isStopped)

            Spacer(minLength: 8)

            if state.isStopped {
                Label("Stopped", systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.green.opacity(0.18), in: Capsule())
                    .transition(.scale.combined(with: .opacity))
            } else {
                Button(intent: StopTripIntent()) {
                    Label("Stop", systemImage: "stop.fill")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: state.isStopped)
    }
}
