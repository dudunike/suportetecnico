import ReplayKit
import AVFoundation
import CoreImage
import UIKit
import CocoaMQTT

/// Extensão de transmissão: envia a tela ao vivo, grava e executa os comandos do atendente.
final class SampleHandler: RPBroadcastSampleHandler, CocoaMQTTDelegate {

    private let host = "broker.emqx.io"
    private let port: UInt16 = 8084
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])
    private var mqtt: CocoaMQTT?
    private var connected = false
    private var lastFrame: CFTimeInterval = 0
    private var fpsCount = 0
    private var fpsValue = 0

    private var writer: AVAssetWriter?
    private var videoInput: AVAssetWriterInput?
    private var audioInput: AVAssetWriterInput?
    private var recording = false

    private var timers: [Timer] = []

    private var base: String { "supml/" + Store.prefix + "/" + Store.suffix }

    // MARK: - Ciclo de vida

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        UIDevice.current.isBatteryMonitoringEnabled = true
        Store.locked = false
        Store.dark = false
        connect()

        let fps = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.fpsValue = self.fpsCount
            self.fpsCount = 0
        }
        let state = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            self?.sendState()
        }
        RunLoop.main.add(fps, forMode: .common)
        RunLoop.main.add(state, forMode: .common)
        timers = [fps, state]
        sendState()
    }

    override func broadcastFinished() {
        timers.forEach { $0.invalidate() }
        timers.removeAll()
        stopRecording()
        pub(base + "/presence", "{\"online\":false}", retained: true)
        mqtt?.disconnect()
        mqtt = nil
        Store.heartbeat = 0
    }

    // MARK: - Conexão

    private func connect() {
        let clientId = "c" + Store.code + String(Int.random(in: 100000...999999))
        let socket = CocoaMQTTWebSocket(uri: "/mqtt")
        let client = CocoaMQTT(clientID: clientId, host: host, port: port, socket: socket)
        client.enableSSL = true
        client.keepAlive = 30
        client.autoReconnect = true
        client.autoReconnectTimeInterval = 3
        client.cleanSession = true
        let will = CocoaMQTTWill(topic: base + "/presence", message: "{\"online\":false}")
        will.qos = .qos1
        will.retained = true
        client.will = will
        client.delegate = self
        mqtt = client
        _ = client.connect()
    }

    private func pub(_ topic: String, _ text: String, retained: Bool = false) {
        guard let mqtt = mqtt, mqtt.connState == .connected else { return }
        let msg = CocoaMQTTMessage(topic: topic, payload: [UInt8](text.utf8), qos: .qos1, retained: retained)
        mqtt.publish(msg)
    }

    private func pub(_ topic: String, _ data: Data) {
        guard let mqtt = mqtt, mqtt.connState == .connected else { return }
        let msg = CocoaMQTTMessage(topic: topic, payload: [UInt8](data), qos: .qos0, retained: false)
        mqtt.publish(msg)
    }

    private func sendHello() {
        let o: [String: Any] = [
            "t": "hello", "platform": "ios", "code": Store.code,
            "device": UIDevice.current.name, "android": UIDevice.current.systemVersion
        ]
        if let d = try? JSONSerialization.data(withJSONObject: o), let s = String(data: d, encoding: .utf8) {
            pub(base + "/hello", s, retained: true)
        }
    }

    private func sendState() {
        Store.heartbeat = Date().timeIntervalSince1970
        pub("supml/_discover", "{\"p\":\"\(Store.prefix)\",\"s\":\"\(Store.suffix)\",\"platform\":\"ios\"}")
        let o: [String: Any] = [
            "t": "state",
            "dark": Store.dark, "locked": Store.locked,
            "rec": recording, "mic": Store.mic,
            "battery": Int(max(0, UIDevice.current.batteryLevel * 100)),
            "platform": "ios", "acc": false, "over": true,
            "fps": fpsValue, "device": UIDevice.current.name
        ]
        if let d = try? JSONSerialization.data(withJSONObject: o), let s = String(data: d, encoding: .utf8) {
            pub(base + "/state", s, retained: true)
        }
    }

    // MARK: - Comandos

    private func handle(_ raw: String) {
        guard let data = raw.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let t = obj["t"] as? String else { return }

        switch t {
        case "text":
            if let v = obj["value"] as? String {
                DispatchQueue.main.async { UIPasteboard.general.string = v }
            }
        case "dark":
            Store.dark = obj["on"] as? Bool ?? false
            Bridge.post()
            sendState()
        case "lock":
            Store.locked = obj["on"] as? Bool ?? false
            if let p = obj["pin"] as? String, p.count >= 4 { Store.pin = String(p.prefix(4)) }
            Bridge.post()
            sendState()
        case "screenoff":
            Store.dark = true
            Bridge.post()
            sendState()
        case "rec":
            let on = obj["on"] as? Bool ?? false
            if on != recording { on ? startRecording() : stopRecording() }
            sendState()
        case "mic":
            Store.mic = obj["on"] as? Bool ?? true
            sendState()
        case "open":
            if let u = obj["url"] as? String, u.hasPrefix("http") {
                Store.pendingURL = u
                Bridge.post()
            }
        case "info":
            sendState()
        default:
            break
        }
    }

    // MARK: - Vídeo

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        switch sampleBufferType {
        case .video:
            let now = CACurrentMediaTime()
            if now - lastFrame >= 0.12 {
                lastFrame = now
                streamFrame(sampleBuffer)
            }
            if recording { appendVideo(sampleBuffer) }
        case .audioMic:
            if recording && Store.mic { appendAudio(sampleBuffer) }
        case .audioApp:
            if recording && !Store.mic { appendAudio(sampleBuffer) }
        @unknown default:
            break
        }
    }

    private func streamFrame(_ sampleBuffer: CMSampleBuffer) {
        guard connected, let mqtt = mqtt, mqtt.connState == .connected else { return }
        guard let pb = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let srcW = CGFloat(CVPixelBufferGetWidth(pb))
        let scale = min(1, CGFloat(Store.width) / max(srcW, 1))
        var image = CIImage(cvPixelBuffer: pb)
        if scale < 1 {
            image = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        }
        let w = max(2, Int(image.extent.width) & ~1)
        let h = max(2, Int(image.extent.height) & ~1)

        guard let jpeg = ciContext.jpegRepresentation(of: image,
                                                      colorSpace: CGColorSpaceCreateDeviceRGB(),
                                                      options: [.compressionQuality: 0.55]) else { return }

        var data = Data(capacity: jpeg.count + 5)
        data.append(1)
        data.append(UInt8((w >> 8) & 0xFF))
        data.append(UInt8(w & 0xFF))
        data.append(UInt8((h >> 8) & 0xFF))
        data.append(UInt8(h & 0xFF))
        data.append(jpeg)
        pub(base + "/video", data)
        fpsCount += 1
    }

    // MARK: - Gravação

    private func startRecording() {
        guard !recording else { return }
        recording = true
    }

    private func ensureWriter(width: Int, height: Int) -> Bool {
        if writer != nil { return true }
        guard let dir = Store.container else { return false }
        let recDir = dir.appendingPathComponent("Recordings", isDirectory: true)
        try? FileManager.default.createDirectory(at: recDir, withIntermediateDirectories: true)
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyyMMdd_HHmmss"
        let url = recDir.appendingPathComponent("SUP_\(fmt.string(from: Date())).mp4")
        guard let w = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { return false }

        let vSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width & ~1,
            AVVideoHeightKey: height & ~1
        ]
        let vin = AVAssetWriterInput(mediaType: .video, outputSettings: vSettings)
        vin.expectsMediaDataInRealTime = true
        if w.canAdd(vin) { w.add(vin) }
        videoInput = vin

        let aSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVNumberOfChannelsKey: 1,
            AVSampleRateKey: 44100,
            AVEncoderBitRateKey: 96000
        ]
        let ain = AVAssetWriterInput(mediaType: .audio, outputSettings: aSettings)
        ain.expectsMediaDataInRealTime = true
        if w.canAdd(ain) { w.add(ain) }
        audioInput = ain

        guard w.startWriting() else { return false }
        w.startSession(atSourceTime: .zero)
        writer = w
        return true
    }

    private func appendVideo(_ sb: CMSampleBuffer) {
        guard let pb = CMSampleBufferGetImageBuffer(sb) else { return }
        guard ensureWriter(width: CVPixelBufferGetWidth(pb), height: CVPixelBufferGetHeight(pb)) else { return }
        guard let input = videoInput, input.isReadyForMoreMediaData else { return }
        input.append(sb)
    }

    private func appendAudio(_ sb: CMSampleBuffer) {
        guard let input = audioInput, writer != nil, input.isReadyForMoreMediaData else { return }
        input.append(sb)
    }

    private func stopRecording() {
        guard recording || writer != nil else { return }
        recording = false
        videoInput?.markAsFinished()
        audioInput?.markAsFinished()
        if let w = writer {
            w.finishWriting { [weak self] in
                self?.writer = nil
                self?.videoInput = nil
                self?.audioInput = nil
            }
        }
    }

    // MARK: - CocoaMQTTDelegate

    func mqtt(_ mqtt: CocoaMQTT, didConnectAck ack: CocoaMQTTConnAck) {
        guard ack == .accept else { return }
        connected = true
        mqtt.subscribe(base + "/cmd", qos: .qos1)
        pub(base + "/presence", "{\"online\":true}", retained: true)
        sendHello()
        sendState()
    }

    func mqtt(_ mqtt: CocoaMQTT, didDisconnectWithError err: Error?) {
        connected = false
    }

    func mqtt(_ mqtt: CocoaMQTT, didReceiveMessage message: CocoaMQTTMessage, id: UInt16) {
        if message.topic.hasSuffix("/cmd"), let s = message.string {
            handle(s)
        }
    }

    func mqtt(_ mqtt: CocoaMQTT, didSubscribeTopic topic: String) {}

    func mqtt(_ mqtt: CocoaMQTT, didSubscribeTopics success: NSDictionary, failed: [String]) {}

    func mqtt(_ mqtt: CocoaMQTT, didUnsubscribeTopic topic: String) {}

    func mqtt(_ mqtt: CocoaMQTT, didPublishMessage message: CocoaMQTTMessage, id: UInt16) {}

    func mqtt(_ mqtt: CocoaMQTT, didPublishAck id: UInt16) {}

    func mqttDidPing(_ mqtt: CocoaMQTT) {}

    func mqttDidReceivePong(_ mqtt: CocoaMQTT) {}
}
