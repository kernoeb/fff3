import Foundation

/// Red, green and blue levels in percent, 0...100.
public struct ChannelLevels: Codable, Hashable, Sendable {
    public var red: Int
    public var green: Int
    public var blue: Int

    public init(red: Int = 100, green: Int = 100, blue: Int = 100) {
        self.red = red
        self.green = green
        self.blue = blue
    }
}

/// Evens out a strip whose LEDs differ from another's. LEDs drift differently when bright and
/// when dim, so there are 2 sets of levels, blended by how bright the light is.
public struct ColorBalance: Codable, Hashable, Sendable {
    public var bright: ChannelLevels
    public var dim: ChannelLevels

    /// The test colour for `dim`. Colours this dark or darker use `dim` alone.
    public static let dimWhite = Rgb(0x333333)

    public init(bright: ChannelLevels = ChannelLevels(), dim: ChannelLevels = ChannelLevels()) {
        self.bright = bright
        self.dim = dim
    }

    public var isNeutral: Bool { self == ColorBalance() }

    /// `brightness` is the strip's own setting in percent: the LEDs are as dim as colour times brightness.
    public func apply(_ color: Rgb, brightness: Int = 100) -> Rgb {
        if isNeutral { return color }
        let value = Double(max(color.red, color.green, color.blue)) / 255 * Double(brightness.clamped(0, 100)) / 100
        let dimValue = Double(Self.dimWhite.red) / 255
        let t = ((value - dimValue) / (1 - dimValue)).clamped(0, 1)
        func scale(_ channel: Int, _ low: Int, _ high: Int) -> Int {
            let percent = Double(low) + (Double(high) - Double(low)) * t
            return Int((Double(channel) * percent.clamped(0, 100) / 100).rounded())
        }
        return Rgb.of(
            scale(color.red, dim.red, bright.red),
            scale(color.green, dim.green, bright.green),
            scale(color.blue, dim.blue, bright.blue)
        )
    }
}
