import Cocoa

/// The Spaces bar of one display, as Accessibility exposes it while Mission Control is open.
/// All rects are in Accessibility coordinates (top-left origin).
struct SpacesBar {
  let displayFrame: CGRect
  /// The display's CGDirectDisplayID (`AXDisplayID`), when the tree provides it.
  let displayID: CGDirectDisplayID?
  let buttonFrames: [CGRect]
  /// Index of the highlighted (blue-banded) space, if any.
  let selectedIndex: Int?
}

/// Reads Mission Control's layout from the Accessibility tree.
///
/// Up to macOS 26 the tree lives in the Dock: Dock > "mc" > "mc.display" > "mc.spaces" >
/// "mc.spaces.list" > one button per space. From macOS 27 the "mc.display" groups are direct
/// children of the WindowManager process instead (27.0 still leaves an empty "mc" stub in the
/// Dock, 27.2 none at all), and a space tile's AXPosition is no longer its top-left corner.
/// On macOS 27 both places are tried, WindowManager first.
final class MissionControlReader {
  /// One process that may host the Mission Control tree.
  private final class Host {
    let bundleID: String
    /// WindowManager reports a space tile's AXPosition as its center, the Dock as its top-left.
    let reportsTileCenters: Bool
    private var pid: pid_t = 0
    private var cached: AXUIElement?

    init(bundleID: String, reportsTileCenters: Bool) {
      self.bundleID = bundleID
      self.reportsTileCenters = reportsTileCenters
    }

    /// Re-resolves the element if the process restarted.
    func element() -> AXUIElement? {
      guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first else {
        cached = nil
        pid = 0
        return nil
      }
      if app.processIdentifier != pid || cached == nil {
        pid = app.processIdentifier
        cached = AXUIElementCreateApplication(pid)
      }
      return cached
    }
  }

  private let hosts: [Host] = {
    let dock = Host(bundleID: "com.apple.dock", reportsTileCenters: false)
    // Before macOS 27 the WindowManager process never hosts the tree; don't query it there.
    guard ProcessInfo.processInfo.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 27, minorVersion: 0, patchVersion: 0)) else {
      return [dock]
    }
    return [Host(bundleID: "com.apple.WindowManager", reportsTileCenters: true), dock]
  }()

  init() {
    // The default timeout is about 6 s. Setting it on the system-wide element makes it the
    // global default, so no busy Dock or WindowManager can stall the 60 Hz timer for long.
    AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.25)
  }

  /// Returns nil when Mission Control is not open.
  func spacesBars() -> [SpacesBar]? {
    for host in hosts {
      guard let app = host.element() else { continue }
      let displays = displayGroups(in: app)
      if !displays.isEmpty { return displays.map { bar(for: $0, centers: host.reportsTileCenters) } }
    }
    return nil
  }

  /// The "mc.display" groups, either directly under the app (macOS 27) or under its "mc" group.
  private func displayGroups(in app: AXUIElement) -> [AXUIElement] {
    let top = children(app)
    let direct = top.filter { identifier($0) == "mc.display" }
    if !direct.isEmpty { return direct }
    return top.filter { identifier($0) == "mc" }.flatMap(children).filter { identifier($0) == "mc.display" }
  }

  private func bar(for display: AXUIElement, centers: Bool) -> SpacesBar {
    let spaces = children(display).filter { identifier($0) == "mc.spaces" }
    let list = spaces.flatMap(children).first { identifier($0) == "mc.spaces.list" }
    let buttons = (list.map(children) ?? []).filter { button in
      // The "+" button sits next to the list on every version seen so far; ignore it if it moves in.
      !identifier(button).hasPrefix("mc.spaces.add")
    }
    let selected = list.flatMap { attribute($0, kAXSelectedChildrenAttribute) as? [AXUIElement] }?.first
    let displayID = (attribute(display, "AXDisplayID") as? NSNumber).map { CGDirectDisplayID($0.uint32Value) }
    return SpacesBar(displayFrame: rawFrame(display),
                     displayID: displayID,
                     buttonFrames: buttons.map { tileFrame($0, centered: centers) },
                     selectedIndex: selected.flatMap { s in buttons.firstIndex { CFEqual($0, s) } })
  }

  /// A space tile's frame, with its origin at the top-left corner.
  private func tileFrame(_ button: AXUIElement, centered: Bool) -> CGRect {
    let raw = rawFrame(button)
    return centered ? raw.offsetBy(dx: -raw.width / 2, dy: -raw.height / 2) : raw
  }

  private func attribute(_ element: AXUIElement, _ name: String) -> AnyObject? {
    var value: AnyObject?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
  }

  private func children(_ element: AXUIElement) -> [AXUIElement] {
    attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? []
  }

  private func identifier(_ element: AXUIElement) -> String {
    attribute(element, kAXIdentifierAttribute) as? String ?? ""
  }

  private func rawFrame(_ element: AXUIElement) -> CGRect {
    var origin = CGPoint.zero
    var size = CGSize.zero
    if let value = attribute(element, kAXPositionAttribute) { AXValueGetValue(value as! AXValue, .cgPoint, &origin) }
    if let value = attribute(element, kAXSizeAttribute) { AXValueGetValue(value as! AXValue, .cgSize, &size) }
    return CGRect(origin: origin, size: size)
  }
}
