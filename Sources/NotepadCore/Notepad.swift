import Foundation

/// The text Edit > Time/Date (F5) inserts: short time, then short date, in the user's locale.
public enum TimeDateStamp {
    public static func string(
        for date: Date = Date(),
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) -> String {
        func format(_ template: String) -> String {
            let formatter = DateFormatter()
            formatter.locale = locale
            formatter.timeZone = timeZone
            formatter.setLocalizedDateFormatFromTemplate(template)
            return formatter.string(from: date)
        }
        return "\(format("jmm")) \(format("yMd"))"
    }
}

/// Files whose first line is exactly `.LOG` get a time stamp appended each time they open.
public enum LogFile {
    public static func isLogFile(_ normalizedText: String) -> Bool {
        normalizedText == ".LOG" || normalizedText.hasPrefix(".LOG\n")
    }
}

/// View > Zoom levels, in percent.
public enum Zoom {
    public static let minimum = 10
    public static let maximum = 500
    public static let step = 10
    public static let standard = 100

    public static func zoomedIn(_ zoom: Int) -> Int { min(zoom + step, maximum) }
    public static func zoomedOut(_ zoom: Int) -> Int { max(zoom - step, minimum) }
}
