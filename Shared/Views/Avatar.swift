import SwiftUI

/// People are round, agents are square: the shape says who is talking.
struct Avatar: View {
    let name: String
    let kind: DeviceKind
    var size: CGFloat = 34

    private var initials: String {
        name.split(separator: " ").prefix(2).compactMap { $0.first.map(String.init) }.joined().uppercased()
    }

    var body: some View {
        let color = kind == .agent ? Color.buccanetAgent : Color.buccanetSignal
        Text(initials)
            .font(.system(size: size * 0.36, weight: .semibold, design: kind == .agent ? .monospaced : .default))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background(color.opacity(0.16), in: kind == .agent ? AnyShape(RoundedRectangle(cornerRadius: size * 0.22)) : AnyShape(Circle()))
    }
}
