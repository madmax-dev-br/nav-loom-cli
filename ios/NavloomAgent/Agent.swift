// navloom iOS agent: a UI test that never ends. It waits for commands in a folder on the Mac (the simulator
// shares the Mac's file system) and answers each one there. Commands, one per file `cmd`, answered in `out`:
//   size                          -> "W H" in points
//   tree <bundle>                 -> capture in the format navloom parses (uiautomator-like XML)
//   launch <bundle> <fresh 0|1>   activate                    tap X Y | long X Y MS | double X Y
//   swipe X0 Y0 X1 Y1 MS          drag the finger in MS milliseconds (velocity follows)
//   text <string>                 home                         shot <path.png>
import XCTest

final class NavloomAgent: XCTestCase {
    var app: XCUIApplication?
    var bundle = ""
    var pkgNow = ""

    func testServe() throws {
        let env = ProcessInfo.processInfo.environment
        guard let dir = env["NAVLOOM_DIR"] else { XCTFail("NAVLOOM_DIR missing"); return }
        let fm = FileManager.default
        let cmdPath = dir + "/cmd", outPath = dir + "/out"
        try? "ready \(Date().timeIntervalSince1970)".write(toFile: dir + "/ready", atomically: true, encoding: .utf8)
        while !fm.fileExists(atPath: dir + "/quit") {
            guard let cmd = try? String(contentsOfFile: cmdPath, encoding: .utf8), !cmd.isEmpty else {
                Thread.sleep(forTimeInterval: 0.02); continue
            }
            try? fm.removeItem(atPath: cmdPath)
            var answer: String
            do { answer = try run(cmd.trimmingCharacters(in: .whitespacesAndNewlines)) }
            catch { answer = "ERR \(error)" }
            try? answer.write(toFile: outPath + ".tmp", atomically: true, encoding: .utf8)
            try? fm.moveItem(atPath: outPath + ".tmp", toPath: outPath)
        }
    }

    func current() -> XCUIApplication { app ?? XCUIApplication(bundleIdentifier: bundle) }

    func point(_ x: Double, _ y: Double) -> XCUICoordinate {
        let a = current()
        return a.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: x, dy: y))
    }

    func run(_ line: String) throws -> String {
        let p = line.split(separator: " ", maxSplits: 1).map(String.init)
        let args = p.count > 1 ? p[1] : ""
        let n = args.split(separator: " ").compactMap { Double($0) }
        switch p[0] {
        case "size":
            let f = XCUIScreen.main.screenshot().image.size
            return "\(Int(f.width)) \(Int(f.height))"
        case "launch":
            let a = args.split(separator: " ").map(String.init)
            bundle = a[0]; app = XCUIApplication(bundleIdentifier: bundle)
            if a.count > 1 && a[1] == "1" { app!.terminate(); app!.launch() } else { app!.activate() }
            return "ok"
        case "activate":
            current().activate(); return "ok"
        case "tree":
            if !args.isEmpty && args != bundle { bundle = args; app = XCUIApplication(bundleIdentifier: args) }
            return try tree()
        case "tap":
            point(n[0], n[1]).tap(); return "ok"
        case "double":
            point(n[0], n[1]).doubleTap(); return "ok"
        case "long":
            point(n[0], n[1]).press(forDuration: (n.count > 2 ? n[2] : 800) / 1000); return "ok"
        case "swipe":
            let dist = hypot(n[2] - n[0], n[3] - n[1]), secs = max((n.count > 4 ? n[4] : 300) / 1000, 0.05)
            let v = XCUIGestureVelocity(rawValue: CGFloat(max(dist / secs, 60)))
            point(n[0], n[1]).press(forDuration: 0.02, thenDragTo: point(n[2], n[3]), withVelocity: v, thenHoldForDuration: 0)
            return "ok"
        case "text":
            current().typeText(args); return "ok"
        case "home":
            XCUIDevice.shared.press(.home); return "ok"
        case "shot":
            try XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: args)); return "ok"
        default:
            return "ERR unknown command \(p[0])"
        }
    }

    // ---- tree in the uiautomator shape that lib/parse.awk reads
    func esc(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "\n", with: "&#10;")
    }
    static let tappable: Set<XCUIElement.ElementType> = [.button, .link, .cell, .tab, .menuItem, .segmentedControl, .key,
                                                          .switch, .toggle, .slider, .stepper, .image, .icon, .radioButton, .checkBox]
    static let inputs: Set<XCUIElement.ElementType> = [.textField, .secureTextField, .searchField, .textView]
    static let scrolls: Set<XCUIElement.ElementType> = [.scrollView, .table, .collectionView, .webView]

    func typeName(_ t: XCUIElement.ElementType) -> String {
        let names: [XCUIElement.ElementType: String] = [.application: "Application", .window: "Window", .other: "Other",
            .button: "Button", .staticText: "StaticText", .textField: "TextField", .secureTextField: "SecureTextField",
            .searchField: "SearchField", .textView: "TextView", .image: "Image", .cell: "Cell", .table: "Table",
            .collectionView: "CollectionView", .scrollView: "ScrollView", .switch: "Switch", .toggle: "Toggle",
            .tabBar: "TabBar", .tab: "Tab", .navigationBar: "NavigationBar", .link: "Link", .slider: "Slider",
            .segmentedControl: "SegmentedControl", .alert: "Alert", .sheet: "Sheet", .keyboard: "Keyboard",
            .key: "Key", .webView: "WebView", .picker: "Picker", .pickerWheel: "PickerWheel", .toolbar: "Toolbar",
            .progressIndicator: "ProgressBar", .activityIndicator: "ProgressBar", .menuItem: "MenuItem", .icon: "Icon"]
        return names[t] ?? "Other"
    }

    func node(_ s: XCUIElementSnapshot, _ out: inout String) {
        let f = s.frame
        let t = s.elementType
        var text = s.label
        let value = (s.value as? String) ?? ((s.value as? NSNumber)?.stringValue ?? "")
        if Self.inputs.contains(t) { text = value.isEmpty ? s.label : value }
        if t == .staticText && text.isEmpty { text = value }
        let clickable = Self.tappable.contains(t) && t != .image ? true : (t == .image && !s.identifier.isEmpty)
        let checkable = t == .switch || t == .toggle || t == .checkBox || t == .radioButton
        let isKeyboard = t == .keyboard
        out += "<node class=\"XCUIElementType\(typeName(t))\" text=\"\(esc(text))\" resource-id=\"\(esc(s.identifier))\""
        out += " content-desc=\"\" hint=\"\(esc(s.placeholderValue ?? ""))\" package=\"\(esc(pkgNow))\""
        out += " clickable=\"\(clickable && !isKeyboard)\" long-clickable=\"false\" checkable=\"\(checkable)\""
        out += " checked=\"\(checkable && (value == "1" || value.lowercased() == "on"))\" enabled=\"\(s.isEnabled)\""
        out += " focused=\"\(s.hasFocus)\" scrollable=\"\(Self.scrolls.contains(t))\" password=\"\(t == .secureTextField)\""
        out += " selected=\"\(s.isSelected)\""
        out += " bounds=\"[\(Int(f.minX)),\(Int(f.minY))][\(Int(f.maxX)),\(Int(f.maxY))]\""
        if s.children.isEmpty { out += " />"; return }
        out += ">"
        for c in s.children where !isKeyboard { node(c, &out) }
        out += "</node>"
    }

    func tree() throws -> String {
        var a = current()
        var pkg = bundle
        if a.state != .runningForeground {   // another app is in front (home screen, share sheet...)
            pkg = "com.apple.springboard"; a = XCUIApplication(bundleIdentifier: pkg)
        }
        pkgNow = pkg
        let t0 = Date().timeIntervalSince1970
        let snap = try a.snapshot()
        let t1 = Date().timeIntervalSince1970
        var xml = "<?xml version='1.0' encoding='UTF-8' standalone='yes' ?><hierarchy rotation=\"0\">"
        node(snap, &xml)
        xml += "</hierarchy>"
        let kbd = a.keyboards.count > 0
        var head = "@@ACT topResumedActivity=App{0 u0 \(pkg)/Main}\n"
        head += "@@FOCUS mCurrentFocus=Window{0 u0 \(pkg)/\(pkg).Main}\n"
        head += "@@IME mInputShown=\(kbd)\n"
        head += "@@T0 \(String(format: "%.3f", t0))\n@@T1 \(String(format: "%.3f", t1 + 0.9))\n@@XML\n"
        return head + xml
    }
}
