import SwiftUI
import ReplayKit
import AVFoundation

extension Notification.Name {
    static let bridge = Notification.Name("com.suporteml.bridge")
}

@MainActor
final class AppModel: ObservableObject {
    @Published var code: String = Store.code
    @Published var server: String = Store.server
    @Published var mic: Bool = Store.mic
    @Published var width: Int = Store.width

    @Published var live = false
    @Published var locked = false
    @Published var dark = false
    @Published var recordings: [URL] = []

    private var timer: Timer?
    private var savedBrightness: CGFloat?

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let callback: CFNotificationCallback = { _, _, _, _, _ in
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .bridge, object: nil)
            }
        }
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            Unmanaged.passUnretained(self).toOpaque(),
            callback,
            Store.cmdNotification as CFString, nil, .deliverImmediately
        )
        NotificationCenter.default.addObserver(forName: .bridge, object: nil, queue: .main) { [weak self] _ in
            self?.tick()
        }
        let t = Timer(timeInterval: 0.6, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        loadRecordings()
    }

    func tick() {
        let pend = Store.pendingURL
        if !pend.isEmpty, let u = URL(string: pend) {
            Store.pendingURL = ""
            DispatchQueue.main.async { UIApplication.shared.open(u) }
        }
        let hb = Date().timeIntervalSince1970 - Store.heartbeat
        let newLive = Store.heartbeat > 0 && hb < 3
        if newLive != live { live = newLive }
        if locked != Store.locked { locked = Store.locked }
        if dark != Store.dark { dark = Store.dark }
        applyBrightness()
    }

    private func applyBrightness() {
        let dim = dark || locked
        if dim {
            if savedBrightness == nil { savedBrightness = UIScreen.main.brightness }
            if UIScreen.main.brightness > 0.02 { UIScreen.main.brightness = 0.0 }
        } else if let b = savedBrightness {
            UIScreen.main.brightness = b
            savedBrightness = nil
        }
    }

    func prepare() {
        Store.server = server.trimmingCharacters(in: .whitespaces)
        Store.code = code
        Store.mic = mic
        Store.width = width
        RPScreenRecorder.shared().isMicrophoneEnabled = mic
        UIApplication.shared.isIdleTimerDisabled = true
    }

    func unlock(_ entry: String) {
        guard entry == Store.pin else { return }
        Store.locked = false
        Store.dark = false
        locked = false
        dark = false
        Bridge.post()
        applyBrightness()
    }

    func setPrefix(_ p: String) {
        let d = p.filter { $0.isNumber }
        if d.count >= 3 { Store.prefix = String(d.prefix(3)) }
        code = Store.code
    }

    func setCode(_ c: String) {
        let digits = c.filter { $0.isNumber }
        guard digits.count >= 4 else { return }
        code = String(digits.prefix(6))
        Store.code = code
    }

    func newCode() {
        code = String(Int.random(in: 100000...999999))
        Store.code = code
    }

    func loadRecordings() {
        guard let dir = Store.container?.appendingPathComponent("Recordings") else { return }
        let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey])) ?? []
        recordings = files.filter { $0.pathExtension == "mp4" }
            .sorted { a, b in
                let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return da > db
            }
    }
}
