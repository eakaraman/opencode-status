import Foundation
import Combine

@MainActor
final class LogMonitor: ObservableObject {
    @Published var status: AgentStatus = .offline
    @Published var sessionPath: String?
    @Published var lastActivity: Date?
    @Published var latestMessage: String?
    @Published var sessionStart: Date?

    private let logDir: URL
    private var dirSource: DispatchSourceFileSystemObject?
    private var fileSource: DispatchSourceFileSystemObject?
    private var currentLogURL: URL?
    private var pollTimer: Timer?
    private var dirFD: Int32 = -1
    private var fileFD: Int32 = -1

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        logDir = home.appendingPathComponent(".local/share/opencode/log")
    }

    func start() {
        ensureLogDirExists()
        checkStatus()
        watchLogDirectory()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.checkStatus()
            }
        }
    }

    func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
        cancelSources()
    }

    // MARK: - Process detection

    private func isOpencodeRunning() -> Bool {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        proc.arguments = ["-x", "opencode"]
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
        } catch {
            return false
        }
        proc.waitUntilExit()
        return proc.terminationStatus == 0
    }

    // MARK: - Status checking

    private func checkStatus() {
        guard isOpencodeRunning() else {
            update(status: .offline, message: nil, sessionPath: nil)
            return
        }

        guard let logURL = findLatestLog() else {
            update(status: .busy, message: nil, sessionPath: nil)
            return
        }

        if logURL != currentLogURL {
            watchFile(logURL)
            currentLogURL = logURL
            sessionStart = fileCreationDate(logURL)
        }

        let mtime = fileModificationDate(logURL)
        lastActivity = mtime

        if let mtime = mtime, Date().timeIntervalSince(mtime) > 30 {
            update(status: .idle, message: nil, sessionPath: sessionPath)
            return
        }

        let tailBlock = tail(file: logURL, lines: 500)
        let tailShort = tail(file: logURL, lines: 30)

        // Active streaming — last line is a message.part.delta
        if let lastLine = tailShort.last, lastLine.contains("message.part.delta") {
            update(status: .busy, message: "Streaming response...", sessionPath: guessSessionPath(from: tailBlock))
            return
        }

        // State-transition bus events
        let stateLines = tailBlock.filter { line in
            line.contains("service=bus") && (
                line.contains("permission.asked") ||
                line.contains("question.asked") ||
                line.contains("session.idle")
            )
        }

        if let lastState = stateLines.last {
            if lastState.contains("permission.asked") || lastState.contains("question.asked") {
                update(status: .needsInput, message: extractDetail(from: lastState), sessionPath: guessSessionPath(from: tailBlock))
            } else if lastState.contains("session.idle") {
                update(status: .idle, message: nil, sessionPath: guessSessionPath(from: tailBlock))
            } else {
                update(status: .busy, message: nil, sessionPath: guessSessionPath(from: tailBlock))
            }
        } else if tailBlock.contains(where: { $0.contains("llm") && $0.contains("stream") }) ||
                  tailBlock.contains(where: { $0.contains("session") && ($0.contains("prompt") || $0.contains("loop")) }) {
            update(status: .busy, message: nil, sessionPath: guessSessionPath(from: tailBlock))
        } else {
            update(status: .idle, message: nil, sessionPath: guessSessionPath(from: tailBlock))
        }
    }

    private func update(status newStatus: AgentStatus, message: String?, sessionPath path: String?) {
        status = newStatus
        if let msg = message {
            let trimmed = msg.count > 80 ? String(msg.prefix(80)) + "..." : msg
            latestMessage = trimmed
        } else if newStatus == .idle || newStatus == .offline {
            latestMessage = nil
        }
        if let p = path {
            sessionPath = abbreviatePath(p)
        }
    }

    // MARK: - Log file discovery

    private func findLatestLog() -> URL? {
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: logDir,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: .skipsHiddenFiles
        ) else {
            return nil
        }
        return contents
            .filter { $0.pathExtension == "log" }
            .sorted { a, b in
                let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return da > db
            }
            .first
    }

    // MARK: - File watching

    private func ensureLogDirExists() {
        try? FileManager.default.createDirectory(at: logDir, withIntermediateDirectories: true)
    }

    private func watchLogDirectory() {
        cancelDirSource()

        dirFD = open(logDir.path, O_EVTONLY)
        guard dirFD != -1 else { return }

        dirSource = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: dirFD,
            eventMask: [.write, .extend, .delete, .rename, .revoke],
            queue: .main
        )

        dirSource?.setEventHandler { [weak self] in
            Task { @MainActor [weak self] in
                self?.checkStatus()
            }
        }

        dirSource?.setCancelHandler { [weak self] in
            if let fd = self?.dirFD, fd != -1 {
                close(fd)
                self?.dirFD = -1
            }
        }

        dirSource?.resume()
    }

    private func watchFile(_ url: URL) {
        cancelFileSource()

        fileFD = open(url.path, O_EVTONLY)
        guard fileFD != -1 else { return }

        fileSource = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fileFD,
            eventMask: [.write, .extend, .delete, .rename],
            queue: .main
        )

        fileSource?.setEventHandler { [weak self] in
            Task { @MainActor [weak self] in
                self?.checkStatus()
            }
        }

        fileSource?.setCancelHandler { [weak self] in
            if let fd = self?.fileFD, fd != -1 {
                close(fd)
                self?.fileFD = -1
            }
        }

        fileSource?.resume()
    }

    private func cancelSources() {
        cancelFileSource()
        cancelDirSource()
    }

    private func cancelFileSource() {
        fileSource?.cancel()
        fileSource = nil
        if fileFD != -1 {
            close(fileFD)
            fileFD = -1
        }
    }

    private func cancelDirSource() {
        dirSource?.cancel()
        dirSource = nil
        if dirFD != -1 {
            close(dirFD)
            dirFD = -1
        }
    }

    // MARK: - File helpers

    private func fileModificationDate(_ url: URL) -> Date? {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }

    private func fileCreationDate(_ url: URL) -> Date? {
        (try? url.resourceValues(forKeys: [.creationDateKey]))?.creationDate
    }

    private func tail(file url: URL, lines maxLines: Int) -> [String] {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return [] }
        defer { try? handle.close() }

        let chunkSize = 512
        var buffer = Data()
        let endOffset: UInt64
        do {
            endOffset = try handle.seekToEnd()
        } catch {
            return []
        }

        var offset = endOffset

        for _ in 0..<400 {
            guard offset > 0 else { break }

            let readSize = min(UInt64(chunkSize), offset)
            offset -= readSize

            do {
                try handle.seek(toOffset: offset)
            } catch {
                break
            }

            guard let data = try? handle.read(upToCount: Int(readSize)) else { break }
            buffer.insert(contentsOf: data, at: 0)

            if let str = String(data: buffer, encoding: .utf8) {
                let lines = str.components(separatedBy: .newlines)
                if lines.count > maxLines + 1 {
                    return Array(lines.suffix(maxLines))
                }
            }
        }

        guard let str = String(data: buffer, encoding: .utf8) else { return [] }
        return str.components(separatedBy: .newlines).suffix(maxLines)
    }

    // MARK: - Parsing helpers

    private func guessSessionPath(from lines: [String]) -> String? {
        for line in lines.reversed() {
            if let range = line.range(of: "cwd=") {
                var path = String(line[range.upperBound...])
                if let space = path.firstIndex(of: " ") {
                    path = String(path[..<space])
                }
                if !path.isEmpty {
                    return path
                }
            }
        }
        return nil
    }

    private func extractDetail(from line: String) -> String {
        if line.contains("permission.asked") {
            return "Permission requested"
        } else if line.contains("question.asked") {
            return "Question asked"
        }
        return "Input needed"
    }

    private func abbreviatePath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return URL(fileURLWithPath: path).lastPathComponent
    }
}
