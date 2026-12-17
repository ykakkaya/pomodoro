import ActivityKit
import SwiftUI

/// The Live Activity model shared by the app (which starts/updates/ends the
/// activity) and the NovaCountdown widget extension (which renders it).
/// This file is a member of both targets.
@available(iOS 16.2, *)
struct CountdownAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    /// `focus`, `shortBreak` or `longBreak`.
    var phase: String
    var phaseLabel: String
    /// Localized "Paused" / "Ready".
    var statusLabel: String
    /// Localized "Focus complete!" / "Break over!", shown once the countdown
    /// has run out while the app is not around to start the next phase.
    var finishedLabel: String
    var taskTitle: String?
    var running: Bool
    /// When the running phase ends. The views count down to it on their own.
    var endsAt: Date?
    var remainingSeconds: Int
    var totalSeconds: Int
    var accentArgb: Int
  }
}

@available(iOS 16.2, *)
extension CountdownAttributes.ContentState {
  var accent: Color {
    let argb = UInt32(truncatingIfNeeded: accentArgb)
    return Color(
      red: Double((argb >> 16) & 0xFF) / 255,
      green: Double((argb >> 8) & 0xFF) / 255,
      blue: Double(argb & 0xFF) / 255
    )
  }

  var symbol: String {
    switch phase {
    case "focus": return "brain.head.profile"
    case "longBreak": return "bed.double.fill"
    default: return "cup.and.saucer.fill"
    }
  }

  /// When the running phase started, for the progress bar.
  var startedAt: Date? {
    guard let endsAt else { return nil }
    return endsAt.addingTimeInterval(-Double(totalSeconds))
  }

  /// Remaining time frozen at pause, e.g. "12:05".
  var frozenTime: String {
    String(format: "%02d:%02d", remainingSeconds / 60, remainingSeconds % 60)
  }

  var frozenProgress: Double {
    totalSeconds == 0 ? 0 : 1 - Double(remainingSeconds) / Double(totalSeconds)
  }
}
