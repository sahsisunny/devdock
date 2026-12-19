import Darwin
import Foundation

public enum MCPWriteAction: String, Codable, Equatable, Sendable {
    case openProject = "open_project"
    case addNote = "add_note"
    case toggleChecklistItem = "toggle_checklist_item"
}

public struct MCPWriteRequest: Codable, Equatable, Sendable {
    public let action: MCPWriteAction
    public let client: String
    // open_project
    public let projectId: String?
    public let ide: String?
    // add_note
    public let title: String?
    public let body: String?
    public let tags: [String]?
    // toggle_checklist_item
    public let noteId: String?
    public let itemId: String?
    public let done: Bool?

    public init(
        action: MCPWriteAction,
        client: String,
        projectId: String? = nil,
        ide: String? = nil,
        title: String? = nil,
        body: String? = nil,
        tags: [String]? = nil,
        noteId: String? = nil,
        itemId: String? = nil,
        done: Bool? = nil
    ) {
        self.action = action
        self.client = client
        self.projectId = projectId
        self.ide = ide
        self.title = title
        self.body = body
        self.tags = tags
        self.noteId = noteId
        self.itemId = itemId
        self.done = done
    }
}

public struct MCPWriteResponse: Codable, Equatable, Sendable {
    public let ok: Bool
    public let error: String?
    public let resultJSON: String?
    public let resultCount: Int?
    public let errorOutcome: MCPActivityOutcome?

    public init(
        ok: Bool,
        error: String? = nil,
        resultJSON: String? = nil,
        resultCount: Int? = nil,
        errorOutcome: MCPActivityOutcome? = nil
    ) {
        self.ok = ok
        self.error = error
        self.resultJSON = resultJSON
        self.resultCount = resultCount
        self.errorOutcome = errorOutcome
    }
}

public enum MCPWriteIPCError: Error, LocalizedError, Equatable, Sendable {
    case appNotRunning
    case socketPathTooLong
    case unauthorizedPeer
    case transportFailed(String)
    case invalidResponse

    public var errorDescription: String? {
        switch self {
        case .appNotRunning:
            return "DevDock app is not running. Open DevDock to allow AI apps to make changes."
        case .socketPathTooLong:
            return "Local IPC socket path exceeds macOS Unix socket limit."
        case .unauthorizedPeer:
            return "Rejected IPC connection: peer user does not match current user."
        case .transportFailed(let message):
            return "Failed to communicate with DevDock app: \(message)"
        case .invalidResponse:
            return "Received an invalid response from the DevDock app."
        }
    }
}

public enum MCPWriteIPC {
    public static let maxMessageBytes = 256 * 1024
    public static let defaultTimeoutSeconds: Int = 10

    /// Populates a `sockaddr_un` safely and fails if the UTF-8 path exceeds `sun_path`.
    public static func makeUnixAddress(path: String) throws -> sockaddr_un {
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let utf8 = Array(path.utf8)
        let maxLen = MemoryLayout.size(ofValue: addr.sun_path)
        guard utf8.count < maxLen else {
            throw MCPWriteIPCError.socketPathTooLong
        }
        withUnsafeMutableBytes(of: &addr.sun_path) { buf in
            for (idx, byte) in utf8.enumerated() {
                buf[idx] = byte
            }
            buf[utf8.count] = 0
        }
        return addr
    }

    /// Returns true if the connected Unix domain socket peer runs under the exact same effective UID.
    public static func verifyPeerUID(_ fd: Int32) -> Bool {
        var peerUID: uid_t = 0
        var peerGID: gid_t = 0
        guard getpeereid(fd, &peerUID, &peerGID) == 0 else {
            return false
        }
        return peerUID == geteuid()
    }

    public static func send(
        _ request: MCPWriteRequest,
        to socketURL: URL = DevDockPaths.defaultWriteSocketURL(),
        timeoutSeconds: Int = defaultTimeoutSeconds
    ) throws -> MCPWriteResponse {
        guard FileManager.default.fileExists(atPath: socketURL.path) else {
            throw MCPWriteIPCError.appNotRunning
        }

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else {
            throw MCPWriteIPCError.transportFailed(POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO).localizedDescription)
        }
        defer { close(fd) }

        var tv = timeval(tv_sec: timeoutSeconds, tv_usec: 0)
        _ = setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        _ = setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        var addr = try makeUnixAddress(path: socketURL.path)
        let addrLen = socklen_t(MemoryLayout<sockaddr_un>.size)
        let connected = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                connect(fd, sockPtr, addrLen)
            }
        }
        guard connected == 0 else {
            let err = errno
            if err == ENOENT || err == ECONNREFUSED {
                throw MCPWriteIPCError.appNotRunning
            }
            throw MCPWriteIPCError.transportFailed(POSIXError(POSIXErrorCode(rawValue: err) ?? .EIO).localizedDescription)
        }

        guard verifyPeerUID(fd) else {
            throw MCPWriteIPCError.unauthorizedPeer
        }

        var payload = try JSONEncoder().encode(request)
        guard payload.count < maxMessageBytes else {
            throw MCPWriteIPCError.transportFailed("Request exceeds 256 KB limit.")
        }
        payload.append(0x0A)

        try writeAll(fd: fd, data: payload)
        let responseData = try readLine(fd: fd, maxBytes: maxMessageBytes)
        guard !responseData.isEmpty,
              let response = try? JSONDecoder().decode(MCPWriteResponse.self, from: responseData) else {
            throw MCPWriteIPCError.invalidResponse
        }
        return response
    }

    public static func writeAll(fd: Int32, data: Data) throws {
        try data.withUnsafeBytes { rawBuffer in
            guard let base = rawBuffer.baseAddress else { return }
            var totalSent = 0
            while totalSent < rawBuffer.count {
                let sent = write(fd, base.advanced(by: totalSent), rawBuffer.count - totalSent)
                if sent < 0 {
                    if errno == EINTR { continue }
                    throw MCPWriteIPCError.transportFailed(POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO).localizedDescription)
                }
                totalSent += sent
            }
        }
    }

    public static func readLine(fd: Int32, maxBytes: Int) throws -> Data {
        var result = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while result.count < maxBytes {
            let n = read(fd, &chunk, min(chunk.count, maxBytes - result.count))
            if n < 0 {
                if errno == EINTR { continue }
                throw MCPWriteIPCError.transportFailed(POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO).localizedDescription)
            }
            if n == 0 {
                break
            }
            if let newlineIdx = chunk[0..<n].firstIndex(of: 0x0A) {
                result.append(contentsOf: chunk[0..<newlineIdx])
                break
            }
            result.append(contentsOf: chunk[0..<n])
        }
        return result
    }
}
