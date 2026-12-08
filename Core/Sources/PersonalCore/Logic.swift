import Foundation

public struct TimeSpan: Equatable {
    public let start: Date
    public let end: Date
    public init(start: Date, end: Date) { self.start = start; self.end = end }
    public func clipped(to interval: DateInterval) -> TimeSpan? {
        let a = max(start, interval.start), b = min(end, interval.end)
        return a < b ? TimeSpan(start: a, end: b) : nil
    }
    public var minutes: Double { max(0, end.timeIntervalSince(start)/60) }
}
public enum CoreLogic {
    public static func normalizedHex(_ input: String) -> String? {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let raw = trimmed.hasPrefix("#") ? String(trimmed.dropFirst()) : trimmed
        guard raw.count == 6, raw.unicodeScalars.allSatisfy({ "0123456789abcdefABCDEF".unicodeScalars.contains($0) }) else { return nil }
        return "#" + raw.uppercased()
    }
    public static func minutes(_ spans: [TimeSpan], in interval: DateInterval) -> Double {
        // Union overlapping recorded intervals, avoiding double-counted work.
        let sorted = spans.compactMap { $0.clipped(to: interval) }.sorted { $0.start < $1.start }
        var merged: [TimeSpan] = []
        for span in sorted {
            if let last = merged.last, span.start <= last.end {
                merged[merged.count-1] = TimeSpan(start: last.start, end: max(last.end, span.end))
            } else { merged.append(span) }
        }
        return merged.reduce(0) { $0 + $1.minutes }
    }
    public static func marker(_ id: UUID) -> String { "[PersonalOS:\(id.uuidString.lowercased())]" }
    public static func candidateCategory(text: String, names: [String]) -> String? {
        // Deliberately conservative, local and offline. No rewriting or new categories.
        let hits = names.filter { !$0.isEmpty && text.localizedCaseInsensitiveContains($0) }
        return hits.count == 1 ? hits.first : nil
    }
}
