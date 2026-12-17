import ActivityKit
import Flutter
import Foundation

/// Receives timer updates from Dart (`nova/live_countdown`) and mirrors them
/// into a single Live Activity on the lock screen and in the Dynamic Island.
enum LiveCountdownChannel {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "nova/live_countdown",
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      guard call.method == "update", let args = call.arguments as? [String: Any] else {
        result(FlutterMethodNotImplemented)
        return
      }
      if #available(iOS 16.2, *) {
        LiveCountdownManager.shared.apply(args)
      }
      result(nil)
    }
  }
}

@available(iOS 16.2, *)
final class LiveCountdownManager {
  static let shared = LiveCountdownManager()

  /// Updates run one after another, so two quick calls can never both see
  /// "no activity yet" and start two of them.
  private var queue: Task<Void, Never>?

  func apply(_ args: [String: Any]) {
    let previous = queue
    queue = Task {
      await previous?.value
      await self.perform(args)
    }
  }

  private func perform(_ args: [String: Any]) async {
    let inProgress = args["inProgress"] as? Bool ?? false
    let activities = Activity<CountdownAttributes>.activities

    // A fresh, untouched phase has nothing to count down: dismiss.
    guard inProgress, let state = Self.state(from: args) else {
      for activity in activities {
        await activity.end(nil, dismissalPolicy: .immediate)
      }
      return
    }

    // Marks the content stale once the countdown runs out, so the views can
    // switch to the "complete" message even if the app never wakes up.
    let content = ActivityContent(
      state: state,
      staleDate: state.running ? state.endsAt : nil
    )

    if let current = activities.first {
      await current.update(content)
      for extra in activities.dropFirst() {
        await extra.end(nil, dismissalPolicy: .immediate)
      }
      return
    }

    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    do {
      _ = try Activity.request(
        attributes: CountdownAttributes(),
        content: content,
        pushType: nil
      )
    } catch {
      // Starting is only allowed while the app is in the foreground and may be
      // refused by the system; the in-app timer is unaffected either way.
      NSLog("Live Activity request failed: \(error)")
    }
  }

  private static func state(from args: [String: Any]) -> CountdownAttributes.ContentState? {
    guard let phase = args["phase"] as? String,
      let phaseLabel = args["phaseLabel"] as? String
    else { return nil }
    let endsAtMs = (args["endsAtMs"] as? NSNumber)?.doubleValue
    return CountdownAttributes.ContentState(
      phase: phase,
      phaseLabel: phaseLabel,
      statusLabel: args["statusLabel"] as? String ?? "",
      finishedLabel: args["finishedLabel"] as? String ?? "",
      taskTitle: args["taskTitle"] as? String,
      running: args["running"] as? Bool ?? false,
      endsAt: endsAtMs.map { Date(timeIntervalSince1970: $0 / 1000) },
      remainingSeconds: (args["remainingSeconds"] as? NSNumber)?.intValue ?? 0,
      totalSeconds: (args["totalSeconds"] as? NSNumber)?.intValue ?? 0,
      accentArgb: (args["accentArgb"] as? NSNumber)?.intValue ?? 0xFF4F_378A
    )
  }
}
