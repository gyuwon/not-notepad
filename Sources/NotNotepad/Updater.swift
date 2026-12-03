import AppKit
import NotepadCore

/// Checks GitHub Releases for a newer version, and on the user's say-so downloads
/// its disk image, swaps the app for the new one and opens it again.
@MainActor
final class Updater {
    static let shared = Updater()

    private static let latestReleaseURL = URL(string: "https://api.github.com/repos/gyuwon/not-notepad/releases/latest")!
    private static let checkInterval: TimeInterval = 24 * 60 * 60

    private enum Key {
        static let lastCheck = "UpdateLastCheck"
        static let skippedVersion = "UpdateSkippedVersion"
    }

    private let defaults = UserDefaults.standard
    private var timer: Timer?
    private var isBusy = false
    /// A release found by a background check while the app was in the background,
    /// offered once the user comes back to the app instead of interrupting another one.
    private var deferredRelease: Release?

    private var currentVersion: AppVersion? {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String).flatMap(AppVersion.init)
    }

    /// Checks shortly after launch and then once a day. Builds made between releases
    /// (install.sh on a later commit) only check when asked.
    func start() {
        guard let current = currentVersion, !current.isDevelopmentBuild else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in self?.checkIfDue() }
        timer = Timer.scheduledTimer(withTimeInterval: 60 * 60, repeats: true) { _ in
            Task { @MainActor in Updater.shared.checkIfDue() }
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in Updater.shared.offerDeferredRelease() }
        }
    }

    private func checkIfDue() {
        if let last = defaults.object(forKey: Key.lastCheck) as? Date,
           Date().timeIntervalSince(last) < Self.checkInterval { return }
        check(userInitiated: false)
    }

    /// Check for Updates… in the app menu; also says so when there is nothing new.
    func check(userInitiated: Bool) {
        guard !isBusy else { return }
        isBusy = true
        Task {
            defer { isBusy = false }
            do {
                let release = try await fetchLatestRelease()
                defaults.set(Date(), forKey: Key.lastCheck)
                found(release, userInitiated: userInitiated)
            } catch {
                if userInitiated { present(error) }
            }
        }
    }

    private func fetchLatestRelease() async throws -> Release {
        var request = URLRequest(url: Self.latestReleaseURL)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("NotNotepad", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw UpdateError.server(http.statusCode)
        }
        return try JSONDecoder().decode(Release.self, from: data)
    }

    private func found(_ release: Release, userInitiated: Bool) {
        guard let current = currentVersion, let latest = release.version,
              latest > current, release.diskImage != nil
        else {
            if userInitiated { showUpToDate() }
            return
        }
        if !userInitiated {
            guard defaults.string(forKey: Key.skippedVersion) != release.tag else { return }
            guard NSApp.isActive else {
                deferredRelease = release
                return
            }
        }
        offer(release, current: current, latest: latest)
    }

    private func offerDeferredRelease() {
        guard let release = deferredRelease, !isBusy,
              let current = currentVersion, let latest = release.version
        else { return }
        deferredRelease = nil
        offer(release, current: current, latest: latest)
    }

    // MARK: Asking

    private func offer(_ release: Release, current: AppVersion, latest: AppVersion) {
        let alert = NSAlert()
        alert.messageText = "Not Notepad \(latest) is available"
        alert.informativeText = "You have \(current). Not Notepad will quit and open again with your tabs as they were."
        if !release.changes.isEmpty {
            alert.accessoryView = notesView(release.changes)
        }
        alert.addButton(withTitle: "Install and Relaunch")
        alert.addButton(withTitle: "Later")
        alert.addButton(withTitle: "Skip This Version")

        switch alert.runModal() {
        case .alertFirstButtonReturn:
            install(release)
        case .alertThirdButtonReturn:
            defaults.set(release.tag, forKey: Key.skippedVersion)
        default:
            break
        }
    }

    private func notesView(_ notes: String) -> NSView {
        let scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 380, height: 160))
        scrollView.hasVerticalScroller = true
        scrollView.borderType = .bezelBorder
        let textView = NSTextView(frame: scrollView.bounds)
        textView.isEditable = false
        textView.autoresizingMask = [.width]
        textView.textContainerInset = NSSize(width: 4, height: 4)
        textView.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        textView.string = notes
        scrollView.documentView = textView
        return scrollView
    }

    private func showUpToDate() {
        let alert = NSAlert()
        alert.messageText = "Not Notepad is up to date"
        alert.informativeText = "\(currentVersion?.description ?? "This") is the latest version."
        alert.runModal()
    }

    private func present(_ error: Error) {
        let alert = NSAlert(error: error)
        alert.messageText = "Could not update Not Notepad"
        alert.informativeText = error.localizedDescription
        alert.runModal()
    }

    // MARK: Installing

    private func install(_ release: Release) {
        guard let asset = release.diskImage, let expected = release.version else { return }
        isBusy = true
        let target = Bundle.main.bundleURL
        Task {
            defer { isBusy = false }
            do {
                let (download, _) = try await URLSession.shared.download(from: asset.url)
                let staged = try await Task.detached {
                    try Self.stage(diskImage: download, expected: expected, replacing: target)
                }.value
                try Self.swapAfterExit(staged: staged, target: target)
                NSApp.terminate(nil)
            } catch {
                present(error)
                NSWorkspace.shared.open(release.page)
            }
        }
    }

    /// Copies the app out of the disk image next to the running one, after checking
    /// that it is Not Notepad at the expected version and that its signature is intact.
    nonisolated private static func stage(diskImage: URL, expected: AppVersion, replacing target: URL) throws -> URL {
        defer { try? FileManager.default.removeItem(at: diskImage) }
        let mountPoint = FileManager.default.temporaryDirectory
            .appendingPathComponent("NotNotepadUpdate-\(UUID().uuidString)")
        try run("/usr/bin/hdiutil", "attach", diskImage.path, "-nobrowse", "-readonly", "-noautoopen",
                "-mountpoint", mountPoint.path)
        defer { try? run("/usr/bin/hdiutil", "detach", mountPoint.path, "-force") }

        let contents = try FileManager.default.contentsOfDirectory(at: mountPoint, includingPropertiesForKeys: nil)
        guard let app = contents.first(where: { $0.pathExtension == "app" }),
              let bundle = Bundle(url: app),
              bundle.bundleIdentifier == Bundle.main.bundleIdentifier,
              let version = (bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
                .flatMap(AppVersion.init),
              version == expected
        else { throw UpdateError.unexpectedDiskImage }
        try run("/usr/bin/codesign", "--verify", "--deep", "--strict", app.path)

        let staged = target.deletingLastPathComponent().appendingPathComponent(".\(target.lastPathComponent).update")
        try? FileManager.default.removeItem(at: staged)
        do {
            try run("/usr/bin/ditto", app.path, staged.path)
        } catch {
            throw UpdateError.cannotWrite(target.deletingLastPathComponent().path)
        }
        return staged
    }

    /// Starts a shell that waits for this process to quit, puts the staged app in
    /// place of the running one (putting the old one back if that fails) and opens it.
    nonisolated private static func swapAfterExit(staged: URL, target: URL) throws {
        let script = """
            while /bin/kill -0 "$1" 2>/dev/null; do /bin/sleep 0.2; done
            /bin/rm -rf "$3.old"
            if /bin/mv "$3" "$3.old"; then
                if /bin/mv "$2" "$3"; then /bin/rm -rf "$3.old"; else /bin/mv "$3.old" "$3"; fi
            fi
            /usr/bin/open "$3"
            """
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", script, "sh", String(ProcessInfo.processInfo.processIdentifier),
                             staged.path, target.path]
        try process.run()
    }

    @discardableResult
    nonisolated private static func run(_ tool: String, _ arguments: String...) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = output
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let text = String(decoding: data, as: UTF8.self)
        guard process.terminationStatus == 0 else {
            throw UpdateError.toolFailed(URL(fileURLWithPath: tool).lastPathComponent, text)
        }
        return text
    }
}

enum UpdateError: LocalizedError {
    case server(Int)
    case unexpectedDiskImage
    case cannotWrite(String)
    case toolFailed(String, String)

    var errorDescription: String? {
        switch self {
        case .server(let status):
            "GitHub answered with status \(status). Try again later."
        case .unexpectedDiskImage:
            "The downloaded disk image does not hold the expected version of Not Notepad."
        case .cannotWrite(let folder):
            "Not Notepad cannot write to \(folder). Download the new version from the release page instead."
        case .toolFailed(let tool, let output):
            "\(tool) failed: \(output.trimmingCharacters(in: .whitespacesAndNewlines))"
        }
    }
}
