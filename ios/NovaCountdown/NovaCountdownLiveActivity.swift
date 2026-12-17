import ActivityKit
import SwiftUI
import WidgetKit

/// Lock-screen banner and Dynamic Island for the running pomodoro.
///
/// While running, every time display is a `Text(timerInterval:)` /
/// `ProgressView(timerInterval:)`, which the system animates on its own: the
/// app sends one update per start/pause/phase change, never per second.
@available(iOS 16.2, *)
struct NovaCountdownLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: CountdownAttributes.self) { context in
      LockScreenView(state: context.state, isStale: context.isStale)
        .activityBackgroundTint(Color.black.opacity(0.55))
        .activitySystemActionForegroundColor(context.state.accent)
    } dynamicIsland: { context in
      let state = context.state
      let stale = context.isStale
      return DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Label(state.phaseLabel, systemImage: state.symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(state.accent)
            .lineLimit(1)
            .padding(.leading, 4)
        }
        DynamicIslandExpandedRegion(.trailing) {
          TimeText(state: state, isStale: stale)
            .font(.title2.weight(.bold))
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .frame(maxWidth: 110, alignment: .trailing)
            .padding(.trailing, 4)
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(alignment: .leading, spacing: 6) {
            if let task = state.taskTitle {
              Text(task)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            PhaseProgress(state: state, isStale: stale)
          }
          .padding(.horizontal, 4)
        }
      } compactLeading: {
        Image(systemName: state.symbol)
          .foregroundStyle(state.accent)
      } compactTrailing: {
        TimeText(state: state, isStale: stale)
          .monospacedDigit()
          .multilineTextAlignment(.trailing)
          .frame(maxWidth: 52)
          .foregroundStyle(state.accent)
      } minimal: {
        Image(systemName: state.running ? state.symbol : "pause.fill")
          .foregroundStyle(state.accent)
      }
      .keylineTint(state.accent)
    }
  }
}

@available(iOS 16.2, *)
private struct LockScreenView: View {
  let state: CountdownAttributes.ContentState
  let isStale: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(alignment: .center) {
        VStack(alignment: .leading, spacing: 2) {
          Label(state.phaseLabel, systemImage: state.symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(state.accent)
          if let task = state.taskTitle {
            Text(task)
              .font(.footnote)
              .foregroundStyle(.secondary)
              .lineLimit(1)
          }
          if !state.running {
            Text(state.statusLabel)
              .font(.caption)
              .foregroundStyle(.secondary)
          }
        }
        Spacer(minLength: 8)
        TimeText(state: state, isStale: isStale)
          .font(.system(size: 40, weight: .bold, design: .rounded))
          .monospacedDigit()
          .multilineTextAlignment(.trailing)
          .minimumScaleFactor(0.5)
          .lineLimit(1)
      }
      PhaseProgress(state: state, isStale: isStale)
    }
    .padding(16)
  }
}

/// Counts down by itself while running; shows the frozen time when paused and
/// the "complete" message once the countdown has run out.
@available(iOS 16.2, *)
private struct TimeText: View {
  let state: CountdownAttributes.ContentState
  let isStale: Bool

  var body: some View {
    if state.running, let endsAt = state.endsAt {
      if isStale || endsAt <= Date() {
        Text(state.finishedLabel)
          .font(.footnote.weight(.semibold))
      } else {
        Text(timerInterval: Date()...endsAt, countsDown: true)
      }
    } else {
      Text(state.frozenTime)
    }
  }
}

@available(iOS 16.2, *)
private struct PhaseProgress: View {
  let state: CountdownAttributes.ContentState
  let isStale: Bool

  var body: some View {
    Group {
      if state.running, let start = state.startedAt, let end = state.endsAt,
        !isStale, end > Date()
      {
        ProgressView(timerInterval: start...end, countsDown: false) {
          EmptyView()
        } currentValueLabel: {
          EmptyView()
        }
      } else {
        ProgressView(value: state.running ? 1 : state.frozenProgress)
      }
    }
    .progressViewStyle(.linear)
    .tint(state.accent)
  }
}
