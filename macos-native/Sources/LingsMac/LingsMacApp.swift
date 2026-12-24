import SwiftUI
import AppKit

extension Notification.Name {
    static let lingsFocusSearch = Notification.Name("studio.lings.focusSearch")
}

final class LingsAppDelegate: NSObject, NSApplicationDelegate {
    var onSpaceKey: (() -> Bool)?
    private var keyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 49, !event.isARepeat else { return event } // Spacebar
            // Ignore if typing inside any text field / text view or modal sheet is open
            if let firstResponder = NSApp.keyWindow?.firstResponder,
               firstResponder is NSTextView || firstResponder is NSTextField {
                return event
            }
            if NSApp.keyWindow?.attachedSheet != nil {
                return event
            }
            if let handled = self?.onSpaceKey?(), handled {
                return nil
            }
            return event
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    deinit {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }
}

@main
struct LingsMacApp: App {
    @NSApplicationDelegateAdaptor(LingsAppDelegate.self) private var appDelegate
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup("Lings") {
            ContentView(state: state)
                .onAppear {
                    appDelegate.onSpaceKey = { [weak state] in
                        guard let state = state,
                              state.editingItem == nil,
                              !state.showSettings,
                              !state.showAbout,
                              state.copyResult == nil else {
                            return false
                        }
                        state.togglePlayFromSpacebar()
                        return true
                    }
                }
        }
        .defaultSize(width: 1280, height: 780)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button(state.l10n.addLibrary) {
                    state.pickAndAddLibrary()
                }
                .keyboardShortcut("o", modifiers: .command)

                Button(state.l10n.rescan) {
                    state.rescanAll()
                }
                .keyboardShortcut("r", modifiers: .command)
            }
            CommandGroup(after: .textEditing) {
                Button(state.l10n.tr("聚焦搜索", "Focus Search")) {
                    NotificationCenter.default.post(name: .lingsFocusSearch, object: nil)
                }
                .keyboardShortcut("f", modifiers: .command)
            }
        }
    }
}
