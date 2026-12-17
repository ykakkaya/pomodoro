import SwiftUI
import WidgetKit

/// The extension's deployment target is iOS 16.2, the first release with the
/// ActivityKit content APIs used here, so no availability checks are needed.
@main
struct NovaCountdownBundle: WidgetBundle {
  var body: some Widget {
    NovaCountdownLiveActivity()
  }
}
