import SwiftUI

/// Pairing, once: the relay's address and the 6-character code from the Mac (`npm run phone -- code`).
struct PairingView: View {
    @ObservedObject var relay: Relay
    @State private var address = ""
    @State private var code = ""
    @State private var error: String?
    @State private var busy = false
    @FocusState private var focus: Field?
    enum Field { case address, code }

    private var cleanCode: String { code.uppercased().filter { $0.isLetter || $0.isNumber } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text("DERBY")
                    .font(Fonts.sign(44))
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.bottom, 8)
                Text("Pair this phone with your Mac to see your chats here")
                    .font(Fonts.ui(17))
                    .foregroundStyle(Palette.ink)
                    .padding(.bottom, 28)

                label("Relay address")
                TextField("", text: $address, prompt: Text("http://192.168.1.20:8787").foregroundStyle(Palette.inkMuted))
                    .font(Fonts.mono(16))
                    .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .focused($focus, equals: .address).submitLabel(.next).onSubmit { focus = .code }
                    .modifier(FieldStyle())
                    .padding(.bottom, 6)
                Text("On your Mac, run npm run relay. Use your Mac's Wi-Fi address and port 8787")
                    .font(Fonts.ui(13)).foregroundStyle(Palette.inkMuted)
                    .padding(.bottom, 22)

                label("Code from your Mac")
                TextField("", text: $code, prompt: Text("6 characters").foregroundStyle(Palette.inkMuted))
                    .font(Fonts.mono(24))
                    .textInputAutocapitalization(.characters).autocorrectionDisabled()
                    .focused($focus, equals: .code).submitLabel(.go).onSubmit { Task { await pair() } }
                    .onChange(of: code) { code = String(code.uppercased().prefix(9)) }
                    .modifier(FieldStyle())
                    .padding(.bottom, 6)
                Text("Run npm run phone -- code on your Mac. A code works once, for 10 minutes")
                    .font(Fonts.ui(13)).foregroundStyle(Palette.inkMuted)
                    .padding(.bottom, 24)

                if let error {
                    Text(error).font(Fonts.ui(15, .bold)).foregroundStyle(Palette.redInk)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 14)
                        .accessibilityAddTraits(.updatesFrequently)
                }

                Button { Task { await pair() } } label: {
                    Text(busy ? "Pairing…" : "Pair")
                        .font(Fonts.ui(17, .bold))
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .foregroundStyle(Palette.onRedInk)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Palette.redInk))
                }
                .disabled(busy || cleanCode.count != 6 || address.isEmpty)
                .opacity(busy || cleanCode.count != 6 || address.isEmpty ? 0.5 : 1)

                Text("Derby sees chat names and states only, never what you or the AI wrote")
                    .font(Fonts.ui(13)).foregroundStyle(Palette.inkMuted)
                    .padding(.top, 18)
            }
            .padding(.horizontal, 16).padding(.top, 24).padding(.bottom, 32)
        }
        .background(Palette.black)
        .onAppear { if address.isEmpty { address = relay.savedAddress } }
        .task { await debugAutoPair() }
    }

    private func pair() async {
        guard !busy, cleanCode.count == 6 else { return }
        busy = true; error = nil
        error = await relay.pair(address: address, code: cleanCode)
        busy = false
    }

    /// Debug builds only: `-relay http://… -pairCode ABC123` pairs without typing (simulator tests).
    private func debugAutoPair() async {
        #if DEBUG
        let d = UserDefaults.standard
        if !Self.autoPaired, let a = d.string(forKey: "relay"), let c = d.string(forKey: "pairCode") {
            Self.autoPaired = true   // once per launch: a code works only once
            address = a; code = c
            await pair()
        }
        #endif
    }

    private static var autoPaired = false

    private func label(_ s: String) -> some View {
        Text(s).font(Fonts.ui(13, .bold)).foregroundStyle(Palette.inkMuted).padding(.bottom, 8)
    }
}

private struct FieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 12).frame(minHeight: 48)
            .background(RoundedRectangle(cornerRadius: 10).fill(Palette.surfaceRaised))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Palette.line, lineWidth: 1.5))
    }
}
