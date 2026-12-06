import Foundation

/// Estado compartilhado entre o app e a extensão de transmissão (App Group).
enum Store {
    static let group = "group.com.suporteml.app"
    static let cmdNotification = "com.suporteml.app.cmd"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: group) ?? .standard
    }

    static var server: String {
        get { defaults.string(forKey: "server") ?? "" }
        set { defaults.set(newValue, forKey: "server") }
    }

    static var prefix: String {
        get {
            if let c = defaults.string(forKey: "prefix"), c.count == 3 { return c }
            let c = String(Int.random(in: 100...999))
            defaults.set(c, forKey: "prefix")
            return c
        }
        set { defaults.set(newValue, forKey: "prefix") }
    }

    static var suffix: String {
        get {
            if let c = defaults.string(forKey: "suffix"), c.count == 3 { return c }
            let c = String(Int.random(in: 100...999))
            defaults.set(c, forKey: "suffix")
            return c
        }
        set { defaults.set(newValue, forKey: "suffix") }
    }

    static var code: String {
        get { prefix + suffix }
        set {
            let d = newValue.filter { $0.isNumber }
            if d.count >= 3 { prefix = String(d.prefix(3)) }
            if d.count >= 6 { suffix = String(d.dropFirst(3).prefix(3)) }
        }
    }

    static var width: Int {
        get { defaults.object(forKey: "width") as? Int ?? 720 }
        set { defaults.set(newValue, forKey: "width") }
    }

    static var mic: Bool {
        get { defaults.object(forKey: "mic") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "mic") }
    }

    static var locked: Bool {
        get { defaults.bool(forKey: "locked") }
        set { defaults.set(newValue, forKey: "locked") }
    }

    static var dark: Bool {
        get { defaults.bool(forKey: "dark") }
        set { defaults.set(newValue, forKey: "dark") }
    }

    static var pin: String {
        get { defaults.string(forKey: "pin") ?? "1234" }
        set { defaults.set(newValue, forKey: "pin") }
    }

    static var pendingURL: String {
        get { defaults.string(forKey: "pending_url") ?? "" }
        set { defaults.set(newValue, forKey: "pending_url") }
    }

    static var heartbeat: Double {
        get { defaults.double(forKey: "hb") }
        set { defaults.set(newValue, forKey: "hb") }
    }

    static var container: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
    }

    /// Converte o endereço configurado em URL de WebSocket.
    static func wsURL() -> URL? {
        var s = server.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return nil }
        if s.hasPrefix("https://") { s = "wss://" + s.dropFirst(8) }
        else if s.hasPrefix("http://") { s = "ws://" + s.dropFirst(7) }
        else if !s.hasPrefix("ws://") && !s.hasPrefix("wss://") { s = "wss://" + s }
        while s.hasSuffix("/") { s.removeLast() }
        if !s.hasSuffix("/ws") { s += "/ws" }
        return URL(string: s)
    }
}

/// Ponte app <-> extensão por notificações Darwin (funciona com o app em segundo plano).
enum Bridge {
    static func post() {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(Store.cmdNotification as CFString),
            nil, nil, true
        )
    }
}
