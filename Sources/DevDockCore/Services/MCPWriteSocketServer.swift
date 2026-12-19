import Darwin
import DevDockReadKit
import Foundation

public final class MCPWriteSocketServer: @unchecked Sendable {
    public typealias RequestHandler = @Sendable (MCPWriteRequest) async -> MCPWriteResponse

    public let socketURL: URL
    private let handler: RequestHandler
    private let stateLock = NSLock()
    private var listenFD: Int32 = -1
    private var isRunning = false
    private let acceptQueue = DispatchQueue(label: "com.devdock.mcp.write-socket.accept", qos: .userInitiated)
    private let clientQueue = DispatchQueue(label: "com.devdock.mcp.write-socket.client", qos: .userInitiated, attributes: .concurrent)

    public init(
        socketURL: URL = DevDockPaths.defaultWriteSocketURL(),
        handler: @escaping RequestHandler
    ) {
        self.socketURL = socketURL
        self.handler = handler
    }

    deinit {
        stop()
    }

    public var running: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return isRunning
    }

    public func start() throws {
        stateLock.lock()
        if isRunning {
            stateLock.unlock()
            return
        }
        stateLock.unlock()

        let parentDir = socketURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)

        // Remove any stale socket file left from a previous crash.
        if FileManager.default.fileExists(atPath: socketURL.path) {
            unlink(socketURL.path)
        }

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else {
            throw MCPWriteIPCError.transportFailed(POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO).localizedDescription)
        }

        var addr: sockaddr_un
        do {
            addr = try MCPWriteIPC.makeUnixAddress(path: socketURL.path)
        } catch {
            close(fd)
            throw error
        }

        let addrLen = socklen_t(MemoryLayout<sockaddr_un>.size)
        // Temporarily narrow umask so the socket is created owner-only (0600) with no race window.
        let prevMask = umask(0o177)
        let bound = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                bind(fd, sockPtr, addrLen)
            }
        }
        umask(prevMask)

        guard bound == 0 else {
            let err = POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            close(fd)
            throw MCPWriteIPCError.transportFailed(err.localizedDescription)
        }

        _ = chmod(socketURL.path, 0o600)

        guard listen(fd, 16) == 0 else {
            let err = POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
            close(fd)
            unlink(socketURL.path)
            throw MCPWriteIPCError.transportFailed(err.localizedDescription)
        }

        stateLock.lock()
        listenFD = fd
        isRunning = true
        stateLock.unlock()

        acceptQueue.async { [weak self] in
            self?.acceptLoop(fd: fd)
        }
    }

    public func stop() {
        stateLock.lock()
        guard isRunning else {
            stateLock.unlock()
            return
        }
        let fd = listenFD
        listenFD = -1
        isRunning = false
        stateLock.unlock()

        if fd >= 0 {
            shutdown(fd, SHUT_RDWR)
            close(fd)
        }
        unlink(socketURL.path)
    }

    private func acceptLoop(fd: Int32) {
        while true {
            var storage = sockaddr_storage()
            var len = socklen_t(MemoryLayout<sockaddr_storage>.size)
            let clientFD = withUnsafeMutablePointer(to: &storage) { ptr in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                    accept(fd, sockPtr, &len)
                }
            }

            if clientFD < 0 {
                let err = errno
                if err == EINTR { continue }
                stateLock.lock()
                let stillRunning = isRunning
                stateLock.unlock()
                if !stillRunning { break }
                continue
            }

            // Reject any connection from a different user immediately.
            guard MCPWriteIPC.verifyPeerUID(clientFD) else {
                close(clientFD)
                continue
            }

            clientQueue.async { [weak self] in
                guard let self else {
                    close(clientFD)
                    return
                }
                self.handleClient(clientFD)
            }
        }
    }

    private func handleClient(_ clientFD: Int32) {
        var tv = timeval(tv_sec: MCPWriteIPC.defaultTimeoutSeconds, tv_usec: 0)
        _ = setsockopt(clientFD, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        _ = setsockopt(clientFD, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        let requestData: Data
        do {
            requestData = try MCPWriteIPC.readLine(fd: clientFD, maxBytes: MCPWriteIPC.maxMessageBytes)
        } catch {
            sendResponse(MCPWriteResponse(ok: false, error: "Failed to read request.", errorOutcome: .error), to: clientFD)
            close(clientFD)
            return
        }

        guard !requestData.isEmpty,
              let request = try? JSONDecoder().decode(MCPWriteRequest.self, from: requestData) else {
            sendResponse(MCPWriteResponse(ok: false, error: "Invalid request payload.", errorOutcome: .error), to: clientFD)
            close(clientFD)
            return
        }

        let handler = self.handler
        let sema = DispatchSemaphore(value: 0)
        final class Box: @unchecked Sendable {
            var response = MCPWriteResponse(ok: false, error: "Internal error.", errorOutcome: .error)
        }
        let box = Box()

        Task {
            box.response = await handler(request)
            sema.signal()
        }
        _ = sema.wait(timeout: .now() + .seconds(MCPWriteIPC.defaultTimeoutSeconds))
        sendResponse(box.response, to: clientFD)
        close(clientFD)
    }

    private func sendResponse(_ response: MCPWriteResponse, to fd: Int32) {
        guard var data = try? JSONEncoder().encode(response) else { return }
        data.append(0x0A)
        try? MCPWriteIPC.writeAll(fd: fd, data: data)
    }
}
