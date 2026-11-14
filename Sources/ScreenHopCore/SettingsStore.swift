import Foundation

/// Loads and saves `AppSettings` as JSON in a single directory.
///
/// Safety: never deletes. Writes are atomic (temp file + rename). A corrupt
/// settings file is kept, renamed to `settings.corrupt-<timestamp>.json`,
/// before defaults are used.
public final class SettingsStore {
    public let directory: URL
    public var fileURL: URL { directory.appendingPathComponent("settings.json") }

    public init(directory: URL) {
        self.directory = directory
    }

    /// `~/Library/Application Support/ScreenHop` for the installed app.
    public static func defaultDirectory() -> URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("ScreenHop", isDirectory: true)
    }

    public struct LoadResult {
        public var settings: AppSettings
        public var warnings: [String]
        public var isFirstRun: Bool
    }

    public func load(defaults: () -> AppSettings = { AppSettings.defaults() }) -> LoadResult {
        guard let data = try? Data(contentsOf: fileURL) else {
            return LoadResult(settings: defaults(), warnings: [], isFirstRun: true)
        }
        if let (settings, warnings) = AppSettings.decode(data) {
            return LoadResult(settings: settings, warnings: warnings, isFirstRun: false)
        }
        let stamp = Int(Date().timeIntervalSince1970)
        let backup = directory.appendingPathComponent("settings.corrupt-\(stamp).json")
        var warning = "Settings file was unreadable; defaults restored."
        if (try? FileManager.default.moveItem(at: fileURL, to: backup)) != nil {
            warning += " The old file was kept as \(backup.lastPathComponent)."
        }
        return LoadResult(settings: defaults(), warnings: [warning], isFirstRun: false)
    }

    public func save(_ settings: AppSettings) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try settings.encoded().write(to: fileURL, options: .atomic)
    }
}
