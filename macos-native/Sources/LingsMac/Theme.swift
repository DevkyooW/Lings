import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

struct RetroPalette {
    let isDark: Bool

    var outerBg: Color { isDark ? Color(hex: 0x171C19) : Color(hex: 0xC5CEC4) }
    var paper: Color { isDark ? Color(hex: 0x24251F) : Color(hex: 0xF4EEE3) }
    var paper2: Color { isDark ? Color(hex: 0x302D26) : Color(hex: 0xE9E0D2) }
    var sidebar: Color { isDark ? Color(hex: 0x292821) : Color(hex: 0xDDD2C1) }
    var header: Color { isDark ? Color(hex: 0x302D26) : Color(hex: 0xEADFCE) }
    var statusBar: Color { isDark ? Color(hex: 0x302E28) : Color(hex: 0xD8CBB9) }
    var tableBg: Color { isDark ? Color(hex: 0x22231E) : Color(hex: 0xF3ECDF) }
    var tableHeader: Color { isDark ? Color(hex: 0x39352D) : Color(hex: 0xD4C4AD) }
    var tableHeaderInk: Color { isDark ? Color(hex: 0xD5C8B7) : Color(hex: 0x4D453A) }
    var tableEvenRow: Color { isDark ? Color(hex: 0x292923) : Color(hex: 0xEEE5D8) }
    var tableHoverRow: Color { isDark ? Color(hex: 0x37342C) : Color(hex: 0xE4D2BA) }
    var tableSelectedRow: Color { isDark ? Color(hex: 0x34443C) : Color(hex: 0xC9D2C5) }
    var tableSelectedInk: Color { isDark ? Color(hex: 0xF1EADF) : Color(hex: 0x26312B) }
    var rowBorder: Color { isDark ? Color(hex: 0x484238) : Color(hex: 0xC8BAA6) }
    var footer: Color { isDark ? Color(hex: 0x302D26) : Color(hex: 0xD9CBB8) }

    var caramel: Color { isDark ? Color(hex: 0xA9703F) : Color(hex: 0xB77A3D) }
    var brown: Color { isDark ? Color(hex: 0x9A7654) : Color(hex: 0x76502F) }
    var ink: Color { isDark ? Color(hex: 0xEEE5D8) : Color(hex: 0x292721) }
    var muted: Color { isDark ? Color(hex: 0xB9AA98) : Color(hex: 0x746D62) }
    var subMuted: Color { isDark ? Color(hex: 0x8F8578) : Color(hex: 0x8A7B68) }
    var line: Color { isDark ? Color(hex: 0x655B4D) : Color(hex: 0xB6A995) }
    var signal: Color { isDark ? Color(hex: 0xD56B4D) : Color(hex: 0xB84D33) }
    var oliveDot: Color { Color(hex: 0x68816E) }

    var navHoverBg: Color { isDark ? Color(hex: 0x39372F) : Color(hex: 0xF5ECDD) }
    var navText: Color { isDark ? Color(hex: 0xC2B7A8) : Color(hex: 0x5F594F) }
    var navActiveText: Color { isDark ? Color(hex: 0xFFF6E8) : Color(hex: 0x211F1B) }
    var navBorder: Color { isDark ? Color(hex: 0x655B4D) : Color(hex: 0xA8967E) }
    var navShadow: Color { isDark ? Color(hex: 0x704B2E) : Color(hex: 0xB48251) }

    var sideTitle: Color { isDark ? Color(hex: 0xC99C6E) : Color(hex: 0x80633F) }
    var addBtnBg: Color { isDark ? Color(hex: 0x312D26) : Color(hex: 0xE6D7C2) }
    var addBtnText: Color { isDark ? Color(hex: 0xD6AE82) : Color(hex: 0x634B32) }
    var addBtnBorder: Color { isDark ? Color(hex: 0x8E6A44) : Color(hex: 0x8E6A44) }

    var inputBg: Color { isDark ? Color(hex: 0x191C1A) : Color(hex: 0xFAF4EA) }
    var inputBorder: Color { isDark ? Color(hex: 0x756856) : Color(hex: 0x5C5145) }
    var workPathBg: Color { isDark ? Color(hex: 0x1C201E) : Color(hex: 0xF0E6D7) }

    var btnBg: Color { isDark ? Color(hex: 0x37342D) : Color(hex: 0xEEE3D4) }
    var btnBorder: Color { isDark ? Color(hex: 0x8A7965) : Color(hex: 0x51483E) }
    var btnText: Color { isDark ? Color(hex: 0xEEE4D7) : Color(hex: 0x38332D) }
    var btnShadow: Color { isDark ? Color(hex: 0x704B2E) : Color(hex: 0xB9824D) }

    var primaryBg: Color { Color(hex: 0x30302B) }
    var primaryBorder: Color { Color(hex: 0x171713) }
    var primaryText: Color { Color(hex: 0xF5ECDF) }

    var formatBadgeBg: Color { Color(hex: 0x6B766E) }
    var formatBadgeBorder: Color { Color(hex: 0x414C45) }
    var ucsBadgeBg: Color { Color(hex: 0xA65A3B) }
    var star: Color { Color(hex: 0xA8652F) }
    var missingRed: Color { Color(hex: 0xB83F31) }

    var dialogBg: Color { isDark ? Color(hex: 0x302D27) : Color(hex: 0xEEE5D7) }
    var dialogHeader: Color { isDark ? Color(hex: 0x3C352C) : Color(hex: 0xD7C5AD) }
    var dialogFooter: Color { isDark ? Color(hex: 0x373229) : Color(hex: 0xDDD0BD) }
    var dangerBg: Color { isDark ? Color(hex: 0x4B2D29) : Color(hex: 0xF5DFDA) }
    var dangerBorder: Color { Color(hex: 0x98594C) }
    var dangerText: Color { isDark ? Color(hex: 0xFFAD99) : Color(hex: 0xA23E2E) }

    var gridLine: Color { isDark ? Color(hex: 0xD0B894, alpha: 0.045) : Color(hex: 0x8D7B68, alpha: 0.08) }
}

struct RetroFonts {
    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static func ui(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

struct RetroGridBackground: View {
    let baseColor: Color
    let lineColor: Color
    let step: CGFloat

    var body: some View {
        Canvas(opaque: true, colorMode: .linear, rendersAsynchronously: false) { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(baseColor))
            var path = Path()
            var x: CGFloat = 0
            while x <= size.width {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                x += step
            }
            var y: CGFloat = 0
            while y <= size.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                y += step
            }
            context.stroke(path, with: .color(lineColor), lineWidth: 1)
        }
    }
}

struct RetroButtonStyle: ButtonStyle {
    let palette: RetroPalette
    var primary: Bool = false
    var dark: Bool = false
    var compact: Bool = false
    var shadowColor: Color? = nil

    func makeBody(configuration: Configuration) -> some View {
        let bg = primary ? palette.primaryBg : (dark ? Color(hex: 0x292721) : palette.btnBg)
        let fg = (primary || dark) ? palette.primaryText : palette.btnText
        let border = (primary || dark) ? palette.primaryBorder : palette.btnBorder
        let shadow = shadowColor ?? (primary ? palette.signal : palette.btnShadow)
        let offset: CGFloat = configuration.isPressed ? 1 : 3

        configuration.label
            .font(RetroFonts.mono(compact ? 10 : 11, weight: .medium))
            .foregroundColor(fg)
            .padding(.horizontal, compact ? 8 : 12)
            .padding(.vertical, compact ? 5 : 7)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(shadow)
                        .offset(x: offset, y: offset)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(bg)
                    RoundedRectangle(cornerRadius: 2)
                        .stroke(border, lineWidth: 1.5)
                }
            )
            .offset(x: configuration.isPressed ? 2 : 0, y: configuration.isPressed ? 2 : 0)
            .animation(.linear(duration: 0.05), value: configuration.isPressed)
    }
}

struct RetroCheckbox: View {
    let checked: Bool
    let palette: RetroPalette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Rectangle()
                    .fill(checked ? Color(hex: 0x65796E) : palette.inputBg)
                    .frame(width: 14, height: 14)
                    .overlay(
                        Rectangle()
                            .stroke(checked ? Color(hex: 0x35433C) : palette.inputBorder, lineWidth: 1.2)
                    )
                if checked {
                    Rectangle()
                        .fill(Color(hex: 0xE9E1D4))
                        .frame(width: 6, height: 6)
                }
            }
        }
        .buttonStyle(.plain)
    }
}

struct DoubleDivider: View {
    let color: Color
    var vertical: Bool = false

    var body: some View {
        if vertical {
            HStack(spacing: 1) {
                Rectangle().fill(color).frame(width: 1)
                Rectangle().fill(color).frame(width: 1)
            }
        } else {
            VStack(spacing: 1) {
                Rectangle().fill(color).frame(height: 1)
                Rectangle().fill(color).frame(height: 1)
            }
        }
    }
}
