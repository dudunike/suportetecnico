import SwiftUI
import UIKit

struct ContentView: View {
    @EnvironmentObject var model: AppModel
    @State private var showSteps = false
    @State private var showSettings = false
    @State private var showCopied = false

    var body: some View {
        ZStack {
            Color(hex: 0xF2F5F9).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    Text("Atendimento ao vivo: o atendente acompanha sua tela e pode gravar. Funciona com o app em segundo plano.")
                        .font(.system(size: 13))
                        .foregroundColor(Color(hex: 0x6B7686))

                    codeCard
                    primaryButton
                    if model.live { liveBadge }
                    statusCard
                    limitsCard
                    recordingsCard
                    Button("Ajustes do aplicativo") { showSettings = true }
                        .font(.system(size: 12))
                        .foregroundColor(Color(hex: 0x8A94A6))
                        .frame(maxWidth: .infinity)
                }
                .padding(20)
            }

            if model.locked {
                LockView()
            }
        }
        .sheet(isPresented: $showSteps) {
            StepsSheet().environmentObject(model)
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheet().environmentObject(model)
        }
        .onOpenURL { url in
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
            if let p = items?.first(where: { $0.name == "p" })?.value { model.setPrefix(p) }
            if let c = items?.first(where: { $0.name == "c" })?.value { model.setCode(c) }
        }
        .overlay(alignment: .bottom) {
            if showCopied {
                Text("Código copiado")
                    .font(.system(size: 13))
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Color(hex: 0x1B2433))
                    .foregroundColor(.white)
                    .cornerRadius(12)
                    .padding(.bottom, 24)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(Color(hex: 0xFFE600)).frame(width: 46, height: 46)
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .foregroundColor(Color(hex: 0x3483FA))
            }
            VStack(alignment: .leading, spacing: 0) {
                Text("ATENDIMENTO").font(.system(size: 11, weight: .bold)).tracking(2)
                    .foregroundColor(Color(hex: 0x3483FA))
                Text("Suporte Técnico").font(.system(size: 20, weight: .bold))
                    .foregroundColor(Color(hex: 0x0B2447))
            }
            Spacer()
        }
    }

    private var codeCard: some View {
        VStack(spacing: 6) {
            Text("CÓDIGO DE ATENDIMENTO")
                .font(.system(size: 11, weight: .bold)).tracking(1.6)
                .foregroundColor(Color(hex: 0x8A94A6))
            Text(formatted)
                .font(.system(size: 34, weight: .bold, design: .monospaced))
                .tracking(4)
                .foregroundColor(Color(hex: 0x0B2447))
            Text("Informe este código ao atendente")
                .font(.system(size: 12))
                .foregroundColor(Color(hex: 0x8A94A6))
            Button {
                UIPasteboard.general.string = model.code
                showCopied = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { showCopied = false }
            } label: {
                Text("Copiar código")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Color(hex: 0x3483FA))
                    .padding(.horizontal, 16).padding(.vertical, 9)
                    .background(Color(hex: 0xEAF1FE))
                    .cornerRadius(10)
            }
            .padding(.top, 6)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(Color.white)
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color(hex: 0xE6EBF2)))
    }

    private var formatted: String {
        guard model.code.count == 6 else { return model.code }
        let i = model.code.index(model.code.startIndex, offsetBy: 3)
        return String(model.code[..<i]) + " " + String(model.code[i...])
    }

    private var primaryButton: some View {
        Button {
            model.prepare()
            showSteps = true
        } label: {
            Text(model.live ? "Transmissão ativa" : "Preparar transmissão")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(model.live ? Color(hex: 0x00A650) : Color(hex: 0x3483FA))
                .cornerRadius(14)
        }
    }

    private var liveBadge: some View {
        HStack(spacing: 8) {
            Circle().fill(Color(hex: 0x00A650)).frame(width: 8, height: 8)
            Text("Transmitindo agora").font(.system(size: 13, weight: .semibold))
                .foregroundColor(Color(hex: 0x00A650))
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("STATUS").font(.system(size: 11, weight: .bold)).tracking(1.4)
                .foregroundColor(Color(hex: 0x8A94A6))
            row("Servidor", model.server.isEmpty ? "não configurado" : model.server,
                model.server.isEmpty ? .gray : .green)
            row("Transmissão", model.live ? "ao vivo" : "parada", model.live ? .green : .gray)
            row("Tela", model.locked ? "travada" : (model.dark ? "escurecida" : "normal"),
                model.locked ? .orange : (model.dark ? .blue : .gray))
            row("Bateria", "\(Int(max(0, UIDevice.current.batteryLevel * 100)))%", .gray)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color(hex: 0xE6EBF2)))
    }

    private func row(_ label: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Text(label).font(.system(size: 13)).foregroundColor(Color(hex: 0x6B7686))
            Spacer()
            Text(value).font(.system(size: 13, weight: .semibold)).foregroundColor(color)
                .lineLimit(1).truncationMode(.middle)
        }
    }

    private var limitsCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("O QUE FUNCIONA NO IPHONE")
                .font(.system(size: 11, weight: .bold)).tracking(1.4)
                .foregroundColor(Color(hex: 0x8A94A6))
            bullet("Ver a tela ao vivo e gravar com áudio")
            bullet("Escurecer, travar com PIN e desligar a tela")
            bullet("Enviar texto para colar (Ctrl+V) no aparelho")
            Text("O iOS não permite toque remoto em outros apps — o atendente orienta e envia texto.")
                .font(.system(size: 11))
                .foregroundColor(Color(hex: 0x9AA4B2))
                .padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color(hex: 0xE6EBF2)))
    }

    private func bullet(_ s: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 12))
                .foregroundColor(Color(hex: 0x00A650))
            Text(s).font(.system(size: 13)).foregroundColor(Color(hex: 0x334155))
        }
    }

    private var recordingsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("GRAVAÇÕES").font(.system(size: 11, weight: .bold)).tracking(1.4)
                .foregroundColor(Color(hex: 0x8A94A6))
            if model.recordings.isEmpty {
                Text("Nenhuma gravação ainda").font(.system(size: 12))
                    .foregroundColor(Color(hex: 0x9AA4B2))
            } else {
                ForEach(model.recordings, id: \.self) { url in
                    HStack {
                        Text(url.lastPathComponent.replacingOccurrences(of: ".mp4", with: ""))
                            .font(.system(size: 12)).foregroundColor(Color(hex: 0x334155))
                        Spacer()
                        ShareLink(item: url) {
                            Text("Enviar").font(.system(size: 12, weight: .bold))
                                .foregroundColor(Color(hex: 0x3483FA))
                        }
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color(hex: 0xE6EBF2)))
        .onAppear { model.loadRecordings() }
    }
}

// MARK: - Trava com PIN

struct LockView: View {
    @EnvironmentObject var model: AppModel
    @State private var entry = ""
    @State private var error = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 16) {
                Text("ATENDIMENTO").font(.system(size: 11, weight: .bold)).tracking(4)
                    .foregroundColor(Color(hex: 0xFFE600))
                Text("Atendimento em andamento")
                    .font(.system(size: 21, weight: .semibold)).foregroundColor(.white)
                Text("Seu aparelho está sendo verificado.\nDigite o código informado pelo atendente.")
                    .font(.system(size: 13)).multilineTextAlignment(.center)
                    .foregroundColor(Color(hex: 0x9AA4B2))
                Text(error ? "Código incorreto" : dots)
                    .font(.system(size: 24)).tracking(8)
                    .foregroundColor(error ? Color(hex: 0xFF5252) : .white)
                    .padding(.top, 6)

                keypad
            }
            .padding(24)
        }
    }

    private var dots: String {
        String(repeating: "●", count: entry.count) + String(repeating: "○", count: 4 - entry.count)
    }

    private var keypad: some View {
        VStack(spacing: 10) {
            ForEach([["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["", "0", "del"]], id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(row, id: \.self) { key in
                        if key.isEmpty {
                            Color.clear.frame(width: 74, height: 58)
                        } else {
                            Button {
                                tap(key)
                            } label: {
                                Text(key == "del" ? "⌫" : key)
                                    .font(.system(size: 22)).foregroundColor(.white)
                                    .frame(width: 74, height: 58)
                                    .background(Color(hex: 0x161C26))
                                    .cornerRadius(16)
                            }
                        }
                    }
                }
            }
        }
        .padding(.top, 10)
    }

    private func tap(_ key: String) {
        error = false
        if key == "del" {
            if !entry.isEmpty { entry.removeLast() }
        } else if entry.count < 4 {
            entry += key
        }
        if entry.count == 4 {
            let value = entry
            if value == Store.pin {
                entry = ""
                model.unlock(value)
            } else {
                error = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { entry = ""; error = false }
            }
        }
    }
}

// MARK: - Passos

struct StepsSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Como iniciar a transmissão")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(Color(hex: 0x0B2447))
                    step(1, "Toque em Preparar abaixo (liga o microfone e salva o código).")
                    step(2, "Abra a Central de Controle (deslize do canto superior direito).")
                    step(3, "Toque e segure o botão de gravação da tela.")
                    step(4, "Escolha “Suporte ML” e toque em “Iniciar transmissão”.")
                    step(5, "Informe o código ao atendente. Pode sair do app e usar o Mercado Livre normalmente.")
                    Text("Para encerrar: toque no ícone vermelho da barra de status e pare a transmissão.")
                        .font(.system(size: 12))
                        .foregroundColor(Color(hex: 0x8A94A6))
                        .padding(.top, 6)
                    Button {
                        model.prepare()
                        dismiss()
                    } label: {
                        Text("Preparar agora")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(Color(hex: 0x3483FA))
                            .cornerRadius(14)
                    }
                    .padding(.top, 10)
                }
                .padding(20)
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(n)")
                .font(.system(size: 13, weight: .bold)).foregroundColor(.white)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color(hex: 0x3483FA)))
            Text(text).font(.system(size: 14)).foregroundColor(Color(hex: 0x334155))
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Ajustes

struct SettingsSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) var dismiss
    @State private var server = ""
    @State private var quality = 1
    @State private var mic = true

    var body: some View {
        NavigationView {
            Form {
                Section("Servidor de suporte") {
                    TextField("https://seu-servidor.com", text: $server)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                }
                Section("Qualidade") {
                    Picker("Qualidade", selection: $quality) {
                        Text("Baixa (480p)").tag(0)
                        Text("Média (720p)").tag(1)
                        Text("Alta (1080p)").tag(2)
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    Toggle("Gravar áudio do microfone", isOn: $mic)
                } footer: {
                    Text("Alterações valem na próxima transmissão.")
                }
            }
            .navigationTitle("Ajustes")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        model.server = server
                        model.mic = mic
                        model.width = quality == 0 ? 480 : (quality == 1 ? 720 : 1080)
                        model.prepare()
                        dismiss()
                    }
                }
            }
            .onAppear {
                server = model.server
                quality = model.width <= 480 ? 0 : (model.width <= 720 ? 1 : 2)
                mic = model.mic
            }
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}
