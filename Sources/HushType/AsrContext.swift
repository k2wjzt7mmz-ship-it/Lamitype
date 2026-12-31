import Foundation
import os

private let log = Logger(subsystem: "com.felix.hushtype", category: "asr-context")

/// User-editable context prompt forwarded to Qwen3-ASR as the system prompt.
///
/// File: `~/Library/Application Support/Lamitype/asr_context.txt`
/// - Each line is trimmed.
/// - Blank lines and lines starting with `#` are ignored.
/// - Kept lines are joined with `\n`.
/// - Missing, blank, or comment-only files return `nil`; reading never creates the file.
/// - The result is capped at 500 characters; longer text is truncated with a warning.
/// - Hot-reloaded whenever the file modification time changes.
enum AsrContext {
    static let maximumCharacterCount = 500

    private static let lock = NSLock()
    private static var cachedText: String?
    private static var lastModified: Date?
    private static var fileExisted = false
    private static var asrContextFileURLOverride: URL?

    private static var fileURL: URL {
        asrContextFileURLOverride ?? AppSupportPaths.asrContextFileURL
    }

    /// Current context prompt, or `nil` when no usable file exists.
    /// Cheap enough to call before every transcription: one `stat()` when unchanged.
    static func current() -> String? {
        lock.lock()
        defer { lock.unlock() }

        let url = fileURL
        let fm = FileManager.default

        guard fm.fileExists(atPath: url.path) else {
            if fileExisted {
                cachedText = nil
                lastModified = nil
                fileExisted = false
                log.info("ASR context prompt file removed — context cleared")
            }
            return nil
        }

        let attrs = try? fm.attributesOfItem(atPath: url.path)
        let mtime = attrs?[.modificationDate] as? Date

        if let mtime, mtime == lastModified, fileExisted {
            return cachedText
        }

        guard let contents = try? String(contentsOf: url, encoding: .utf8) else {
            log.warning("Failed to read ASR context prompt file at \(url.path, privacy: .public)")
            cachedText = nil
            lastModified = nil
            fileExisted = false
            return nil
        }

        var lines: [String] = []
        for rawLine in contents.split(whereSeparator: { $0.isNewline }) {
            let line = String(rawLine).trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") {
                continue
            }
            lines.append(line)
        }

        let joined = lines.joined(separator: "\n")
        let result: String?
        if joined.isEmpty {
            result = nil
        } else if joined.count > maximumCharacterCount {
            let capped = String(joined.prefix(maximumCharacterCount))
            log.warning("ASR context prompt is \(joined.count, privacy: .public) characters; truncated to \(maximumCharacterCount, privacy: .public)")
            result = capped
        } else {
            result = joined
        }

        cachedText = result
        lastModified = mtime
        fileExisted = true
        if let result {
            log.info("Loaded ASR context prompt (\(result.count, privacy: .public) characters)")
        }
        return result
    }

    /// Redirects context I/O for tests and resets cached state. Passing `nil`
    /// restores the production URL.
    static func setAsrContextFileURLForTesting(_ url: URL?) {
        lock.lock()
        asrContextFileURLOverride = url
        cachedText = nil
        lastModified = nil
        fileExisted = false
        lock.unlock()
    }
}
