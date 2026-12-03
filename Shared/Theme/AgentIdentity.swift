import Foundation

/// The mark that tells one agent from another: a symbol and a hue picked from the agent's device
/// id. The Android app applies the same rule, so an agent wears the same mark on every device.
struct AgentIdentity: Equatable {
    /// The symbols in their shared order; index i pairs with the palette's agentHue i.
    static let symbols = ["sparkles", "bolt", "leaf", "flame", "cube", "wand.and.stars", "paperplane", "atom"]

    let index: Int

    /// The sum of the device id's UTF-8 bytes, modulo the number of marks.
    init(deviceId: String) {
        index = deviceId.utf8.reduce(0) { $0 + Int($1) } % Self.symbols.count
    }

    var symbol: String { Self.symbols[index] }
}
