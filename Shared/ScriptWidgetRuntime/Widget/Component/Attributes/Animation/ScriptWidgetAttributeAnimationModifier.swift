import Foundation
import CoreFoundation
import SwiftUI

/// Pure timing shared with the browser. Signed custom intervals retain the
/// legacy half-turn convention; all time arithmetic remains finite.
enum ScriptWidgetAnimationPhase {
    static func period(_ value: Double) -> Double {
        guard value.isFinite else { return 10 }
        return abs(value) < 0.25 ? (value < 0 ? -0.25 : 0.25) : value
    }
    static func swingDuration(_ value: Double) -> Double {
        value.isFinite && value > 0 ? min(86_400, max(0.1, value)) : 1
    }
    static func swingDistance(_ value: Double) -> Double {
        value.isFinite ? min(10_000, max(-10_000, value)) : 10
    }
    static func clockAngle(type: String, interval: Double = 10, date: Date, timeZone: TimeZone = .current) -> Double {
        guard date.timeIntervalSince1970.isFinite, (-62_135_596_800...253_402_300_799).contains(date.timeIntervalSince1970) else { return 0 }
        if type == "clock" {
            // Divide before taking the remainder: doubling a very large valid
            // interval must not overflow. The epoch makes midnight continuous.
            return ((date.timeIntervalSinceReferenceDate + Double(timeZone.secondsFromGMT(for: date))) / period(interval)).truncatingRemainder(dividingBy: 2) * 180
        }
        let cycle: Double
        switch type {
        case "clockSecond": cycle = 60
        case "clockMinute", "clockMiniute": cycle = 3600
        case "clockHour": cycle = 43200
        default: return 0
        }
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.hour, .minute, .second, .nanosecond], from: date)
        let seconds = Double((parts.hour ?? 0) * 3600 + (parts.minute ?? 0) * 60 + (parts.second ?? 0)) + Double(parts.nanosecond ?? 0) / 1_000_000_000
        return seconds.truncatingRemainder(dividingBy: cycle) / cycle * 360
    }
    static func swing(elapsed: Double, duration: Double, distance: Double) -> Double {
        guard elapsed.isFinite else { return 0 }
        return sin(elapsed.truncatingRemainder(dividingBy: 2 * swingDuration(duration)) / swingDuration(duration) * .pi) * swingDistance(distance)
    }
}

/// Native host/test controls, never exposed to scripts or package manifests.
struct ScriptWidgetAnimationPreview: Sendable {
    var date: Date? = nil
    var elapsed: Double? = nil
    var live: Bool? = nil
}
private struct ScriptWidgetAnimationPreviewKey: EnvironmentKey {
    static let defaultValue = ScriptWidgetAnimationPreview()
}
extension EnvironmentValues {
    var scriptWidgetAnimationPreview: ScriptWidgetAnimationPreview {
        get { self[ScriptWidgetAnimationPreviewKey.self] }
        set { self[ScriptWidgetAnimationPreviewKey.self] = newValue }
    }
}

/// Uses only public SwiftUI scheduling. The OS may freeze a widget at any
/// point; snapshots, inactive scenes and accessibility settings use rest state.
struct ScriptWidgetAnimationFrame<Content: View>: View {
    var referenceDate: Date? = nil
    @ViewBuilder let content: (Date, Double) -> Content
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.scriptWidgetVisualAccessibility) private var accessibility
    @Environment(\.scriptWidgetAnimationPreview) private var preview
    @State private var start = Date()
    private var fixedDate: Date? { preview.date ?? referenceDate }
    private var live: Bool {
        fixedDate == nil && preview.elapsed == nil && !(accessibility.reduceMotion ?? reduceMotion) && !luminanceReduced &&
            (preview.live ?? (scenePhase == .active))
    }
    var body: some View {
        if live {
            TimelineView(.animation(minimumInterval: 1.0 / 30)) { frame in
                content(frame.date, max(0, frame.date.timeIntervalSince(start)))
            }
        } else {
            content(fixedDate ?? Date(), preview.elapsed.flatMap { $0.isFinite ? $0 : nil } ?? 0)
        }
    }
}

/// A closed path sampled at equally spaced times. Each Fourier coefficient
/// is a vector rotating at an integer multiple of the fundamental frequency.
struct ScriptWidgetMotionPath {
    let duration: Double
    let center: CGSize
    struct Arm {
        let frequency: Int
        let vector: CGSize
    }
    let arms: [Arm]

    init?(_ json: [String: Any]) {
        func number(_ value: Any?) -> Double? {
            guard let n = value as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(),
                  n.doubleValue.isFinite else { return nil }
            return n.doubleValue
        }
        guard let seconds = number(json["duration"]), (2...3600).contains(seconds),
              let points = json["points"] as? [Any], [3, 5, 7].contains(points.count) else { return nil }
        var samples = [CGSize]()
        for point in points {
            guard let pair = point as? [Any], pair.count == 2,
                  let x = number(pair[0]), let y = number(pair[1]),
                  abs(x) <= 256, abs(y) <= 256 else { return nil }
            samples.append(CGSize(width: x, height: y))
        }
        duration = seconds
        let count = Double(samples.count)
        func coefficient(_ frequency: Int) -> CGSize {
            var sum = CGSize.zero
            for (index, point) in samples.enumerated() {
                let angle = -2 * Double.pi * Double(frequency * index) / count
                sum.width += point.width * cos(angle) - point.height * sin(angle)
                sum.height += point.width * sin(angle) + point.height * cos(angle)
            }
            return CGSize(width: sum.width / count, height: sum.height / count)
        }
        center = coefficient(0)
        // Odd counts give each positive frequency a distinct negative partner.
        let limit = samples.count / 2
        arms = (-limit...limit).compactMap { frequency in
            guard frequency != 0 else { return nil }
            let vector = coefficient(frequency)
            guard hypot(vector.width, vector.height) > 1e-9 else { return nil }
            return Arm(frequency: frequency, vector: vector)
        }
    }

    func offset(at date: Date) -> CGSize {
        let time = date.timeIntervalSinceReferenceDate
        guard time.isFinite else { return center }
        let phase = 2 * Double.pi * time.truncatingRemainder(dividingBy: duration) / duration
        return arms.reduce(center) { sum, arm in
            let angle = phase * Double(arm.frequency)
            let v = arm.vector
            return CGSize(width: sum.width + v.width * cos(angle) - v.height * sin(angle),
                          height: sum.height + v.width * sin(angle) + v.height * cos(angle))
        }
    }

    // Build from the inside out. Cancel the innermost rotation on the
    // payload so that text stays upright. Each enclosing arm contributes
    // only the difference between adjacent frequencies.
    func compose(_ content: AnyView, rotate: (AnyView, Double) -> AnyView?) -> AnyView? {
        var view = content
        var previous = 0
        for arm in arms.reversed() {
            let delta = previous - arm.frequency
            guard let turned = rotate(view, duration / (2 * Double(delta))) else { return nil }
            // Avoid pixel rounding each intermediate offset before rotation.
            view = AnyView(turned.transformEffect(CGAffineTransform(
                translationX: arm.vector.width, y: arm.vector.height)))
            previous = arm.frequency
        }
        if previous != 0 {
            guard let turned = rotate(view, duration / (2 * Double(previous))) else { return nil }
            view = turned
        }
        return AnyView(view.transformEffect(CGAffineTransform(translationX: center.width, y: center.height)))
    }
}

private struct ScriptWidgetPathView<Payload: View>: View {
    let content: Payload
    let path: ScriptWidgetMotionPath
    let referenceDate: Date?
    @Environment(\.scriptWidgetAnimationPreview) private var preview
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.scriptWidgetVisualAccessibility) private var accessibility

    private var systemView: AnyView? {
        guard WidgetKitClockHand.isAvailable else { return nil }
        return path.compose(AnyView(content)) { view, interval in
            WidgetKitClockHand.apply(view, period: .custom(interval),
                                     timeZone: TimeZone(secondsFromGMT: 0)!, anchor: .center)
        }
    }

    var body: some View {
        if (accessibility.reduceMotion ?? reduceMotion) || luminanceReduced {
            content.offset(path.offset(at: Date(timeIntervalSinceReferenceDate: 0)))
        } else if preview.date == nil, preview.elapsed == nil, let systemView {
            // A live widget also carries an entry date. Use it only for fallback rendering.
            systemView
        } else {
            ScriptWidgetAnimationFrame(referenceDate: referenceDate) { date, _ in
                content.offset(path.offset(at: date))
            }
        }
    }
}

struct ScriptWidgetAttributeAnimationModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var luminanceReduced
    @Environment(\.scriptWidgetVisualAccessibility) private var preview
    let referenceDate: Date?
    let animationType: String
    private var path: ScriptWidgetMotionPath?
    let clockTimezone: TimeZone
    let clockAnchor: UnitPoint
    let clockCustomInterval: TimeInterval
    let swingDuration: CGFloat
    let swingDirection: SwingAnimationModifier.Direction
    let swingDistance: CGFloat

    private static func number(_ object: [String:Any], _ key: String) -> Double? {
        guard let value = object[key] as? NSNumber, CFGetTypeID(value) != CFBooleanGetTypeID() else { return nil }
        return value.doubleValue
    }
    init(_ element: ScriptWidgetRuntimeElement, referenceDate: Date? = nil) {
        self.referenceDate = referenceDate
        var type = "", zone = TimeZone.current, anchor = UnitPoint.center, interval = 10.0
        var duration = 1.0, distance = 10.0, direction = SwingAnimationModifier.Direction.horizontal
        if let value = element.getPropString("animation") {
            if value.hasPrefix("animation:") {
                do {
                    let decoded = try JSONSerialization.jsonObject(with:Data(value.dropFirst("animation:".count).utf8),options:.fragmentsAllowed)
                    let json = decoded as? [String:Any] ?? [:]
                    type = json["type"] as? String ?? ""
                    if ["clock","clockSecond","clockMinute","clockMiniute","clockHour"].contains(type) {
                        if let name = json["timezone"] as? String { zone = Self.getTimezone(timezone:name) }
                        if let name = json["anchor"] as? String { anchor = ScriptWidgetElementPoint.getPointFromPointValue(name) }
                        interval = ScriptWidgetAnimationPhase.period(Self.number(json,"interval") ?? 10)
                    } else if type == "path" {
                        path = ScriptWidgetMotionPath(json)
                    } else if type == "swing" {
                        duration = ScriptWidgetAnimationPhase.swingDuration(Self.number(json,"duration") ?? 1)
                        distance = ScriptWidgetAnimationPhase.swingDistance(Self.number(json,"distance") ?? 10)
                        if let value = json["direction"] as? String { direction = value == "horizontal" ? .horizontal : .vertical }
                    }
                } catch { type = "error" }
            } else {
                let parts = value.split(separator:",")
                if parts.count == 1 { type = value }
                else if parts.count == 2, parts[0].trimmingCharacters(in:.whitespaces) == "clockCustom",
                        let number = Double(parts[1].trimmingCharacters(in:.whitespaces)), number.isFinite {
                    type = "clock"; interval = ScriptWidgetAnimationPhase.period(number)
                }
            }
        }
        animationType = type; clockTimezone = zone; clockAnchor = anchor; clockCustomInterval = interval
        swingDuration = CGFloat(duration); swingDirection = direction; swingDistance = CGFloat(distance)
    }
    @ViewBuilder func body(content: Content) -> some View {
        if let path {
            ScriptWidgetPathView(content: content, path: path, referenceDate: referenceDate)
        } else {
            existingAnimation(content)
        }
    }
    @ViewBuilder private func existingAnimation(_ content: Content) -> some View {
        #if os(macOS)
        if WidgetKitClockHand.isAvailable {
            // The Mac widget extension moves with WidgetKit's clock-hand effect, like iOS.
            moving(content)
        } else if ["clockSecond","clockMinute","clockMiniute","clockHour"].contains(animationType) {
            // The Mac app's previews show standard clock hands at the current time.
            content.rotationEffect(.degrees(ScriptWidgetAnimationPhase.clockAngle(type:animationType,date:referenceDate ?? Date(),timeZone:clockTimezone)),anchor:clockAnchor)
        } else { content }
        #else
        moving(content)
        #endif
    }
    @ViewBuilder private func moving(_ content: Content) -> some View {
        if ((preview.reduceMotion ?? reduceMotion) || luminanceReduced) && ["clock","swing"].contains(animationType) {
            content
        } else if animationType == "clockSecond" {
            content.clockHandRotationEffect(period:.secondHand,in:clockTimezone,anchor:clockAnchor,referenceDate:referenceDate)
        } else if animationType == "clockMinute" || animationType == "clockMiniute" {
            content.clockHandRotationEffect(period:.minuteHand,in:clockTimezone,anchor:clockAnchor,referenceDate:referenceDate)
        } else if animationType == "clockHour" {
            content.clockHandRotationEffect(period:.hourHand,in:clockTimezone,anchor:clockAnchor,referenceDate:referenceDate)
        } else if animationType == "clock" {
            content.clockHandRotationEffect(period:.custom(clockCustomInterval),in:clockTimezone,anchor:clockAnchor,referenceDate:referenceDate)
        } else if animationType == "swing" {
            content.swingAnimation(duration:swingDuration,direction:swingDirection,distance:swingDistance,referenceDate:referenceDate)
        } else if animationType == "error" { Text("animation json error") }
        else { content }
    }
    static func getTimezone(timezone: String) -> TimeZone { TimeZone(identifier:timezone) ?? .current }
}
