import Cocoa
import SwiftUI

private struct DisplaySection: Identifiable, Equatable {
  let id: String
  let title: String
  let spaces: [Space]
  let currentKey: String?
}

/// The desktops as macOS orders them right now. Desktops can be added, removed or dragged to
/// another position in Mission Control while the window is open, so the list follows along.
private final class SpacesModel: ObservableObject {
  @Published private(set) var sections: [DisplaySection] = []
  private var timer: Timer?
  private var observer: NSObjectProtocol?

  func start() {
    refresh()
    guard timer == nil else { return }
    let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.refresh() }
    timer.tolerance = 0.2
    RunLoop.main.add(timer, forMode: .common)
    self.timer = timer
    observer = NSWorkspace.shared.notificationCenter.addObserver(
      forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
    ) { [weak self] _ in self?.refresh() }
  }

  func stop() {
    timer?.invalidate()
    timer = nil
    if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
    observer = nil
  }

  private func refresh() {
    let sections = Spaces.current().enumerated().map { index, display in
      let screenName = NSScreen.screens.first(where: { $0.displayUUID == display.displayUUID })?.localizedName
      return DisplaySection(id: display.displayUUID,
                            title: screenName ?? "Display \(index + 1)",
                            spaces: display.spaces.filter { $0.desktopNumber != nil },
                            currentKey: display.currentKey)
    }
    // Only publish real changes so typing in a field isn't interrupted every second.
    if sections != self.sections { self.sections = sections }
  }
}

private struct RenameView: View {
  @ObservedObject var store = NameStore.shared
  @ObservedObject var model: SpacesModel

  var body: some View {
    Form {
      ForEach(model.sections) { section in
        Section(section.title) {
          ForEach(section.spaces, id: \.key) { space in
            TextField(text: binding(for: space.key), prompt: Text(space.defaultTitle)) {
              HStack(spacing: 6) {
                Text(space.defaultTitle)
                if space.key == section.currentKey {
                  // The desktop you're on, so the list is easy to match with Mission Control.
                  Circle().fill(Color.accentColor).frame(width: 6, height: 6)
                }
              }
            }
          }
        }
      }
    }
    .formStyle(.grouped)
    .frame(width: 380)
    .fixedSize(horizontal: false, vertical: true)
  }

  private func binding(for key: String) -> Binding<String> {
    Binding(get: { store.names[key] ?? "" }, set: { store.names[key] = $0 })
  }
}

/// Small settings-style window listing every desktop with a name field.
final class RenameWindowController: NSObject, NSWindowDelegate {
  private var window: NSWindow?
  private let model = SpacesModel()

  func show() {
    model.start()
    let window = self.window ?? {
      let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
      window.title = "Desktop Names"
      window.isReleasedWhenClosed = false
      window.delegate = self
      window.contentViewController = NSHostingController(rootView: RenameView(model: model))
      window.center()
      self.window = window
      return window
    }()
    NSApp.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
  }

  func windowWillClose(_ notification: Notification) {
    model.stop()
  }
}
