import SwiftUI
import Fff3Core

/// Evens out strips whose LEDs differ. Every strip shows the same test colour, and the levels
/// change the chosen strip live. Nothing is saved until Save.
struct BalanceSheet: View {
    let model: AppModel
    let theme: Theme
    let accent: Color
    let onAccent: Color
    let close: () -> Void
    @State var stripId: UUID
    @State private var dim = false
    @State private var drafts: [UUID: ColorBalance] = [:]

    private var test: Rgb { dim ? ColorBalance.dimWhite : .white }
    private var balance: ColorBalance {
        drafts[stripId] ?? model.devices.first { $0.id == stripId }?.balance ?? ColorBalance()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Colour balance").font(.system(size: 13, weight: .semibold))
            if model.devices.count > 1 {
                row("Strip") {
                    PillSwitch(options: model.devices.map { ($0.id, name(of: $0)) }, selection: $stripId, accent: accent, theme: theme)
                }
            }
            row("Test") {
                PillSwitch(options: [(false, "White"), (true, "Dim white")], selection: $dim, accent: accent, theme: theme)
            }
            VStack(spacing: 10) {
                channel("Red", \.red)
                channel("Green", \.green)
                channel("Blue", \.blue)
            }
            Text("Every strip shows this colour, so you can compare them. The balance applies to every colour sent, music included, but not to built-in effects.")
                .font(.system(size: 12))
                .foregroundStyle(theme.dim)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                QuietButton(title: "Reset", theme: theme) { update(ColorBalance()) }
                Spacer()
                QuietButton(title: "Cancel", theme: theme) { finish(saving: false) }
                    .keyboardShortcut(.cancelAction)
                QuietButton(title: "Save", theme: theme, accent: accent, prominent: true, onAccent: onAccent) { finish(saving: true) }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 420)
        .background(theme.background)
        .foregroundStyle(theme.text)
        .onAppear { model.beginBalance(test: test) }
        .onChange(of: dim) { _, _ in model.showBalanceTest(test) }
    }

    /// Two strips often share the advertised name: the start of the identifier tells them apart.
    private func name(of device: KnownDevice) -> String {
        let twin = model.devices.contains { $0.id != device.id && $0.displayName == device.displayName }
        return twin ? "\(device.displayName) · \(device.id.uuidString.prefix(4))" : device.displayName
    }

    private func row<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 10) {
            Text(title).font(.system(size: 12)).foregroundStyle(theme.dim).frame(width: 42, alignment: .leading)
            content()
        }
    }

    private func channel(_ title: String, _ key: WritableKeyPath<ChannelLevels, Int>) -> some View {
        let levels: WritableKeyPath<ColorBalance, ChannelLevels> = dim ? \.dim : \.bright
        return HStack(spacing: 10) {
            Text(title).font(.system(size: 12)).frame(width: 42, alignment: .leading)
            LineSlider(
                value: Binding(
                    get: { Double(balance[keyPath: levels][keyPath: key]) },
                    set: { new in
                        var next = balance
                        next[keyPath: levels][keyPath: key] = Int(new)
                        update(next)
                    }
                ),
                range: 0...100, step: 1, accent: accent, theme: theme
            )
            Text("\(balance[keyPath: levels][keyPath: key]) %")
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(theme.dim)
                .frame(width: 42, alignment: .trailing)
        }
    }

    private func update(_ next: ColorBalance) {
        guard next != balance else { return }
        drafts[stripId] = next
        model.previewBalance(stripId, next, test: test)
    }

    private func finish(saving: Bool) {
        model.endBalance(saving: saving ? drafts : nil)
        close()
    }
}
