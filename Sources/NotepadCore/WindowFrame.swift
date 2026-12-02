import CoreGraphics

/// Places a remembered window frame back on screen, so a window saved on a
/// display that is gone or smaller now still opens where it can be reached.
public enum WindowFrame {
    /// Moves and, if needed, shrinks `frame` to fit entirely inside one of
    /// `screens` (their visible frames): the one it overlaps most, or the first
    /// (the main screen) when it overlaps none.
    public static func fit(_ frame: CGRect, in screens: [CGRect]) -> CGRect {
        guard let screen = screens.max(by: { overlap(frame, $0) < overlap(frame, $1) })
            .flatMap({ overlap(frame, $0) > 0 ? $0 : nil }) ?? screens.first
        else { return frame }

        var fitted = frame
        fitted.size.width = min(frame.width, screen.width)
        fitted.size.height = min(frame.height, screen.height)
        fitted.origin.x = min(max(frame.minX, screen.minX), screen.maxX - fitted.width)
        fitted.origin.y = min(max(frame.minY, screen.minY), screen.maxY - fitted.height)
        return fitted
    }

    private static func overlap(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let common = a.intersection(b)
        return common.isNull ? 0 : common.width * common.height
    }
}
