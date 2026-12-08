import SwiftUI
import SwiftData
import Combine
#if os(macOS)
import AppKit
#endif

@main @MainActor struct PersonalOSApp: App {
    private let container: ModelContainer?
    private let failure: String?
    @State private var pinned = true
    #if os(macOS)
    @StateObject private var menuStatus: MenuStatus
    #endif
    init() {
        do {
            let schema = Schema([Record.self, Category.self])
            let enabled = Bundle.main.object(forInfoDictionaryKey: "PersonalOSCloudEnabled") as? String == "YES"
            let cloudID = Bundle.main.object(forInfoDictionaryKey: "PersonalOSCloudContainer") as? String ?? ""
            var config = ModelConfiguration(enabled ? "PersonalOSCloud" : "PersonalOSLocal", schema: schema, cloudKitDatabase: enabled ? .private(cloudID) : .none)
            #if DEBUG
            // UI tests get their own persistent local store and never reset user data.
            let arguments = ProcessInfo.processInfo.arguments
            if let flag = arguments.firstIndex(of: "--ui-test-store"), arguments.indices.contains(flag + 1),
               let id = UUID(uuidString: arguments[flag + 1]) {
                config = ModelConfiguration("PersonalOSUITest-\(id.uuidString)", schema: schema, cloudKitDatabase: .none)
            }
            #endif
            container = try ModelContainer(for: schema, configurations: [config]); failure = nil
        } catch { container = nil; failure = error.localizedDescription }
        #if os(macOS)
        let menuContainer = container
        _menuStatus = StateObject(wrappedValue: MenuStatus(container: menuContainer))
        #endif
    }
    @ViewBuilder private var dashboard: some View {
        if let container {
            Dashboard(pinned: $pinned).modelContainer(container)
                #if os(macOS)
                .frame(minWidth: 360, idealWidth: 420, minHeight: 580)
                .background(WindowPin(pinned: pinned))
                #endif
        } else { ContentUnavailableView("无法打开数据存储", systemImage: "exclamationmark.triangle", description: Text(failure ?? "未知错误")) }
    }
    var body: some Scene {
        #if os(macOS)
        WindowGroup(id: "dashboard") { dashboard }.defaultSize(width: 420, height: 820)
        MenuBarExtra {
            if let container { MenuPanel().modelContainer(container) }
            else { Text(failure ?? "数据存储失败") }
        } label: {
            Label(menuStatus.title, systemImage: "calendar.badge.clock")
        }.menuBarExtraStyle(.window)
        #else
        WindowGroup(id: "dashboard") { dashboard }
        #endif
    }
}
#if os(macOS)
struct WindowPin: NSViewRepresentable {
    var pinned: Bool
    final class Anchor: NSView { var pinned = true; var positioned = false
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); apply() }
        func apply() {
            guard let window else { return }
            window.level = pinned ? .floating : .normal
            if !positioned, let screen = window.screen ?? NSScreen.main {
                let frame = screen.visibleFrame; var bounds = window.frame
                bounds.size.height = min(bounds.height, frame.height - 20)
                bounds.origin = CGPoint(x:frame.maxX-bounds.width-12,y:frame.maxY-bounds.height-12)
                window.setFrame(bounds,display:true); positioned = true
            }
        }
    }
    func makeNSView(context: Context) -> Anchor { let a = Anchor(); a.pinned = pinned; return a }
    func updateNSView(_ nsView: Anchor, context: Context) { nsView.pinned = pinned; nsView.apply() }
}
// Keep the MenuBarExtra label a plain Label. A TimelineView + modelContainer
// inside that label caused an unbounded SwiftUI update loop on macOS 26.5.2.
@MainActor final class MenuStatus: ObservableObject {
    @Published private(set) var title = "Personal OS"
    private let container: ModelContainer?
    private var updates = Set<AnyCancellable>()

    init(container: ModelContainer?) {
        self.container = container
        refresh()
        Timer.publish(every: 60, on: .main, in: .common).autoconnect()
            .sink { [weak self] _ in self?.refresh() }.store(in: &updates)
        NotificationCenter.default.publisher(for: ModelContext.didSave)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.refresh() }.store(in: &updates)
    }

    private func refresh() {
        guard let context = container?.mainContext else { return }
        let records = (try? context.fetch(FetchDescriptor<Record>())) ?? []
        let active = records.first(where:SessionClock.isRunning)
        let nextTitle: String
        if let active {
            let remaining = SessionClock.remaining(active,records:records,now:.now)
            nextTitle = String(active.text.prefix(12)) + " · " + (remaining >= 0 ? "剩余 \(Int(ceil(remaining/60)))m" : "超时 \(Int(ceil(-remaining/60)))m")
        } else { nextTitle = "Personal OS" }
        if title != nextTitle { title = nextTitle }
    }
}
struct MenuPanel: View {
    @Environment(\.openWindow) private var openWindow
    @Query private var records: [Record]
    var body: some View {
        VStack(alignment:.leading, spacing:10) {
            Text("Personal OS").font(.headline)
            TimelineView(.periodic(from: .now, by: 1)) { context in
                if let active = records.first(where:SessionClock.isRunning) {
                    Text(active.text).lineLimit(2); Text(Duration.seconds(SessionClock.elapsed(active,records:records,now:context.date)).formatted(.time(pattern: .hourMinuteSecond))).monospacedDigit()
                } else { Text("当前没有计时任务").foregroundStyle(.secondary) }
            }
            Button("打开工作台") { openWindow(id:"dashboard"); NSApp.activate(ignoringOtherApps:true) }
        }.padding().frame(width:270)
    }
}
#endif
