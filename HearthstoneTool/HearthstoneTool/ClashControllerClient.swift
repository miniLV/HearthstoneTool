import Foundation
import Darwin

public enum ControllerError: Error, Equatable, CustomStringConvertible {
    case invalidEndpoint
    case transport
    case invalidHTTPResponse
    case unauthorized
    case httpStatus(Int)
    case schema(String)

    public var description: String {
        switch self {
        case .invalidEndpoint: return "Invalid controller endpoint"
        case .transport: return "Controller request failed"
        case .invalidHTTPResponse: return "Invalid controller HTTP response"
        case .unauthorized: return "Controller authorization failed"
        case .httpStatus(let status): return "Controller returned HTTP status \(status)"
        case .schema: return "Invalid controller response"
        }
    }
}

public struct ControllerEndpoint: Equatable, Hashable, CustomStringConvertible {
    public let url: URL

    public init(rawValue: String) throws {
        let value = rawValue.contains("://") ? rawValue : "http://\(rawValue)"
        guard let components = URLComponents(string: value),
              let scheme = components.scheme,
              scheme.lowercased() == "http",
              let host = components.host,
              Self.isLoopback(host),
              let port = components.port,
              (1...65_535).contains(port),
              components.user == nil,
              components.password == nil,
              components.query == nil,
              components.fragment == nil,
              components.path.isEmpty || components.path == "/"
        else { throw ControllerError.invalidEndpoint }

        var normalized = URLComponents()
        normalized.scheme = "http"
        normalized.host = Self.normalizedHost(host)
        normalized.port = port
        guard let url = normalized.url else { throw ControllerError.invalidEndpoint }
        self.url = url
    }

    public init(url: URL) throws {
        try self.init(rawValue: url.absoluteString)
    }

    public var baseURL: URL { url }

    public var description: String { url.absoluteString }

    private static func isLoopback(_ host: String) -> Bool {
        let lowercased = host.lowercased()
        return lowercased == "127.0.0.1" || lowercased == "localhost" || lowercased == "::1" || lowercased == "[::1]"
    }

    private static func normalizedHost(_ host: String) -> String {
        host.lowercased()
    }
}

public struct ControllerConfiguration: CustomStringConvertible, CustomDebugStringConvertible {
    public let endpoint: ControllerEndpoint
    public let secret: String?

    public init(endpoint: ControllerEndpoint, secret: String? = nil) {
        self.endpoint = endpoint
        self.secret = secret
    }

    public init(endpoint: URL, secret: String? = nil) throws {
        self.endpoint = try ControllerEndpoint(url: endpoint)
        self.secret = secret
    }

    public var endpointURL: URL { endpoint.url }

    public var description: String {
        "ControllerConfiguration(endpoint: \(endpoint.url.absoluteString), secret: <redacted>)"
    }

    public var debugDescription: String { description }
}

public typealias ClashHTTPTransport = (URLRequest) async throws -> (Data, HTTPURLResponse)

public struct ClashConnectionMetadata: Codable, Equatable {
    public let network: String?
    public let type: String?
    public let sourceIP: String?
    public let sourcePort: String?
    public let destinationIP: String?
    public let destinationPort: String?
    public let host: String?
    public let process: String?
    public let processPath: String?

    public init(
        network: String? = nil,
        type: String? = nil,
        sourceIP: String? = nil,
        sourcePort: String? = nil,
        destinationIP: String? = nil,
        destinationPort: String? = nil,
        host: String? = nil,
        process: String? = nil,
        processPath: String? = nil
    ) {
        self.network = network
        self.type = type
        self.sourceIP = sourceIP
        self.sourcePort = sourcePort
        self.destinationIP = destinationIP
        self.destinationPort = destinationPort
        self.host = host
        self.process = process
        self.processPath = processPath
    }

    private enum CodingKeys: String, CodingKey {
        case network, netWork, type, sourceIP, sourcePort, destinationIP, destinationPort
        case host, process, processPath
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        network = Self.string(from: values, forKey: .network) ?? Self.string(from: values, forKey: .netWork)
        type = Self.string(from: values, forKey: .type)
        sourceIP = Self.string(from: values, forKey: .sourceIP)
        sourcePort = Self.string(from: values, forKey: .sourcePort)
        destinationIP = Self.string(from: values, forKey: .destinationIP)
        destinationPort = Self.string(from: values, forKey: .destinationPort)
        host = Self.string(from: values, forKey: .host)
        process = Self.string(from: values, forKey: .process)
        processPath = Self.string(from: values, forKey: .processPath)
    }

    public func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encodeIfPresent(network, forKey: .network)
        try values.encodeIfPresent(type, forKey: .type)
        try values.encodeIfPresent(sourceIP, forKey: .sourceIP)
        try values.encodeIfPresent(sourcePort, forKey: .sourcePort)
        try values.encodeIfPresent(destinationIP, forKey: .destinationIP)
        try values.encodeIfPresent(destinationPort, forKey: .destinationPort)
        try values.encodeIfPresent(host, forKey: .host)
        try values.encodeIfPresent(process, forKey: .process)
        try values.encodeIfPresent(processPath, forKey: .processPath)
    }

    private static func string(from values: KeyedDecodingContainer<CodingKeys>, forKey key: CodingKeys) -> String? {
        if let value = try? values.decode(String.self, forKey: key) { return value }
        if let value = try? values.decode(Int64.self, forKey: key) { return String(value) }
        if let value = try? values.decode(Double.self, forKey: key) { return String(value) }
        return nil
    }
}

public struct ClashConnection: Codable, Equatable {
    public let id: String
    public let metadata: ClashConnectionMetadata
    public let upload: Int64?
    public let download: Int64?
    public let start: String?
    public let chains: [String]?
    public let rule: String?
    public let rulePayload: String?

    public init(
        id: String,
        metadata: ClashConnectionMetadata,
        upload: Int64? = nil,
        download: Int64? = nil,
        start: String? = nil,
        chains: [String]? = nil,
        rule: String? = nil,
        rulePayload: String? = nil
    ) {
        self.id = id
        self.metadata = metadata
        self.upload = upload
        self.download = download
        self.start = start
        self.chains = chains
        self.rule = rule
        self.rulePayload = rulePayload
    }

    private enum CodingKeys: String, CodingKey {
        case id, metadata, upload, download, start, chains, rule, rulePayload
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        metadata = try values.decode(ClashConnectionMetadata.self, forKey: .metadata)
        upload = Self.int64(from: values, forKey: .upload)
        download = Self.int64(from: values, forKey: .download)
        start = Self.string(from: values, forKey: .start)
        chains = try values.decodeIfPresent([String].self, forKey: .chains)
        rule = try values.decodeIfPresent(String.self, forKey: .rule)
        rulePayload = try values.decodeIfPresent(String.self, forKey: .rulePayload)
    }

    public var isHearthstoneProcess: Bool {
        let rawPath = metadata.processPath
        let pathMatches = ConnectionSelectorSupport.trimmed(rawPath)?.hasSuffix("/Hearthstone.app/Contents/MacOS/Hearthstone") == true
        let nameFallback = metadata.process == "Hearthstone" && (rawPath == nil || rawPath!.isEmpty)
        return pathMatches || nameFallback
    }

    public var diagnosticSummary: String {
        let sourcePort = ConnectionSelectorSupport.port(metadata.sourcePort).map(String.init) ?? "unknown"
        let destinationPort = ConnectionSelectorSupport.port(metadata.destinationPort).map(String.init) ?? "unknown"
        let source = "\(ConnectionSelectorSupport.addressFamily(metadata.sourceIP)):\(sourcePort)"
        let destination = "\(ConnectionSelectorSupport.addressFamily(metadata.destinationIP)):\(destinationPort)"
        let pathState = metadata.processPath?.isEmpty == false ? "present" : "none"
        let hostState = metadata.host?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true ? "empty" : "present"
        return "Hearthstone connection id=#\(diagnosticID) network=\(metadata.network ?? "unknown") source=\(source) destination=\(destination) host=\(hostState) processPath=\(pathState) route=\(routeKind) start=\(start ?? "unknown") upload=\(upload ?? 0) download=\(download ?? 0)"
    }

    public var routeKind: String {
        guard let chains, !chains.isEmpty else { return "unknown" }
        if chains.contains(where: { $0.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "DIRECT" }) {
            return "direct"
        }
        return "proxied(\(chains.count))"
    }

    private var diagnosticID: String {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in id.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return String(format: "%08llx", hash & 0xffff_ffff)
    }

    private static func int64(from values: KeyedDecodingContainer<CodingKeys>, forKey key: CodingKeys) -> Int64? {
        if let value = try? values.decode(Int64.self, forKey: key) { return value }
        if let value = try? values.decode(String.self, forKey: key) { return Int64(value) }
        if let value = try? values.decode(Double.self, forKey: key) { return Int64(value) }
        return nil
    }

    private static func string(from values: KeyedDecodingContainer<CodingKeys>, forKey key: CodingKeys) -> String? {
        if let value = try? values.decode(String.self, forKey: key) { return value }
        if let value = try? values.decode(Int64.self, forKey: key) { return String(value) }
        if let value = try? values.decode(Double.self, forKey: key) { return String(value) }
        return nil
    }
}

public enum ConnectionSelectorError: Error, Equatable, CustomStringConvertible {
    case noCandidate
    case ambiguous(Int)

    public var description: String {
        switch self {
        case .noCandidate: return "No matching Hearthstone game-server connection"
        case .ambiguous(let count): return "Ambiguous Hearthstone game-server connections (\(count))"
        }
    }
}

struct SelectedConnectionIdentity: Equatable, Sendable {
    let controllerID: String
    let network: String
    let type: String?
    let sourceIPv4Address: String
    let sourcePort: UInt16
    let destinationIPv4Address: String
    let destinationPort: UInt16
    let host: String
    let processName: String?
    let processPath: String?

    init(
        controllerID: String,
        network: String,
        type: String?,
        sourceIPv4Address: String,
        sourcePort: UInt16,
        destinationIPv4Address: String,
        destinationPort: UInt16,
        host: String,
        processName: String?,
        processPath: String?
    ) {
        self.controllerID = controllerID
        self.network = network
        self.type = type
        self.sourceIPv4Address = sourceIPv4Address
        self.sourcePort = sourcePort
        self.destinationIPv4Address = destinationIPv4Address
        self.destinationPort = destinationPort
        self.host = host
        self.processName = processName
        self.processPath = processPath
    }

    var sourceIP: String { sourceIPv4Address }
    var destinationIP: String { destinationIPv4Address }
    var process: String? { processName }

}

struct SelectedHearthstoneConnection {
    let connection: ClashConnection
    let identity: SelectedConnectionIdentity
    let destinationEndpoint: GameServerEndpoint

    init(
        connection: ClashConnection,
        identity: SelectedConnectionIdentity,
        destinationEndpoint: GameServerEndpoint
    ) {
        self.connection = connection
        self.identity = identity
        self.destinationEndpoint = destinationEndpoint
    }
}

fileprivate enum ConnectionSelectorSupport {
    static func trimmed(_ value: String?) -> String? {
        value?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func normalized(_ value: String?) -> String? {
        trimmed(value)?.lowercased()
    }

    static func canonicalIPv4(_ rawValue: String?) -> String? {
        guard let value = trimmed(rawValue), !value.isEmpty else { return nil }

        var address = in_addr()
        guard value.withCString({ inet_pton(AF_INET, $0, &address) }) == 1 else { return nil }

        var output = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
        guard output.withUnsafeMutableBufferPointer({ buffer in
            inet_ntop(AF_INET, &address, buffer.baseAddress, socklen_t(buffer.count)) != nil
        }) else { return nil }
        return String(cString: output)
    }

    static func port(_ rawValue: String?) -> UInt16? {
        guard let value = trimmed(rawValue), let port = UInt16(value), port > 0 else { return nil }
        return port
    }

    static func addressFamily(_ rawValue: String?) -> String {
        guard let value = trimmed(rawValue), !value.isEmpty else { return "unknown" }
        if canonicalIPv4(value) != nil { return "IPv4" }

        var address = in6_addr()
        if value.withCString({ inet_pton(AF_INET6, $0, &address) }) == 1 { return "IPv6" }
        return "unknown"
    }
}

fileprivate enum ConnectionIdentityFactory {
    static func make(
        for connection: ClashConnection,
        sourceIPv4Address: String,
        sourcePort: UInt16,
        destinationIPv4Address: String,
        destinationPort: UInt16
    ) -> SelectedConnectionIdentity {
        SelectedConnectionIdentity(
            controllerID: connection.id,
            network: ConnectionSelectorSupport.normalized(connection.metadata.network) ?? "",
            type: ConnectionSelectorSupport.normalized(connection.metadata.type),
            sourceIPv4Address: sourceIPv4Address,
            sourcePort: sourcePort,
            destinationIPv4Address: destinationIPv4Address,
            destinationPort: destinationPort,
            host: ConnectionSelectorSupport.trimmed(connection.metadata.host) ?? "",
            processName: ConnectionSelectorSupport.trimmed(connection.metadata.process),
            processPath: ConnectionSelectorSupport.trimmed(connection.metadata.processPath)
        )
    }

}

public enum ConnectionSelector {
    static func selectHearthstoneGameConnection(
        from connections: [ClashConnection],
        matching endpoint: GameServerEndpoint
    ) throws -> SelectedHearthstoneConnection {
        let candidates = connections.compactMap { connection -> SelectedHearthstoneConnection? in
            guard !connection.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  ConnectionSelectorSupport.normalized(connection.metadata.network) == "tcp",
                  let host = connection.metadata.host,
                  host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  connection.isHearthstoneProcess,
                  let sourceIPv4Address = ConnectionSelectorSupport.canonicalIPv4(connection.metadata.sourceIP),
                  let sourcePort = ConnectionSelectorSupport.port(connection.metadata.sourcePort),
                  let destinationIPv4Address = ConnectionSelectorSupport.canonicalIPv4(connection.metadata.destinationIP),
                  let destinationPort = ConnectionSelectorSupport.port(connection.metadata.destinationPort),
                  destinationIPv4Address == endpoint.ipv4Address,
                  destinationPort == endpoint.port
            else { return nil }

            let identity = ConnectionIdentityFactory.make(
                for: connection,
                sourceIPv4Address: sourceIPv4Address,
                sourcePort: sourcePort,
                destinationIPv4Address: destinationIPv4Address,
                destinationPort: destinationPort
            )
            return SelectedHearthstoneConnection(
                connection: connection,
                identity: identity,
                destinationEndpoint: endpoint
            )
        }

        switch candidates.count {
        case 0: throw ConnectionSelectorError.noCandidate
        case 1: return candidates[0]
        default: throw ConnectionSelectorError.ambiguous(candidates.count)
        }
    }
}

public final class ClashControllerClient: CustomStringConvertible, CustomDebugStringConvertible {
    public let configuration: ControllerConfiguration

    private let transport: ClashHTTPTransport
    private static let pathCharacters = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")

    public init(configuration: ControllerConfiguration, transport: ClashHTTPTransport? = nil) {
        self.configuration = configuration
        self.transport = transport ?? Self.defaultTransport
    }

    public var description: String { "ClashControllerClient(\(configuration.description))" }

    public var debugDescription: String { description }

    @discardableResult
    public func validateVersion() async throws -> String {
        let data = try await send(path: "/version", method: "GET")
        struct VersionResponse: Decodable { let version: String? }
        do {
            let response = try JSONDecoder().decode(VersionResponse.self, from: data)
            guard let version = response.version?.trimmingCharacters(in: .whitespacesAndNewlines), !version.isEmpty else {
                throw ControllerError.schema("version")
            }
            return version
        } catch let error as ControllerError { throw error }
        catch { throw ControllerError.schema("version") }
    }

    public func fetchConnections() async throws -> [ClashConnection] {
        let data = try await send(path: "/connections", method: "GET")
        struct ConnectionsResponse: Decodable {
            let connections: [ClashConnection]?
            enum CodingKeys: String, CodingKey { case connections }
            init(from decoder: Decoder) throws {
                let values = try decoder.container(keyedBy: CodingKeys.self)
                guard values.contains(.connections) else { throw ControllerError.schema("connections") }
                connections = try values.decodeIfPresent([ClashConnection].self, forKey: .connections)
            }
        }
        do {
            return try JSONDecoder().decode(ConnectionsResponse.self, from: data).connections ?? []
        } catch let error as ControllerError { throw error }
        catch { throw ControllerError.schema("connections") }
    }

    public func closeConnection(id: String) async throws {
        guard !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ControllerError.schema("connection id") }
        _ = try await send(path: "/connections/\(Self.escapePathComponent(id))", method: "DELETE")
    }

    private func send(path: String, method: String) async throws -> Data {
        guard let url = Self.makeURL(base: configuration.endpoint.url, path: path) else {
            throw ControllerError.invalidEndpoint
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.cachePolicy = .reloadIgnoringLocalCacheData
        if let secret = configuration.secret, !secret.isEmpty {
            request.setValue("Bearer \(secret)", forHTTPHeaderField: "Authorization")
        }
        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await transport(request)
        } catch let error as ControllerError {
            throw error
        } catch {
            throw ControllerError.transport
        }
        guard (200...299).contains(response.statusCode) else {
            if response.statusCode == 401 || response.statusCode == 403 { throw ControllerError.unauthorized }
            throw ControllerError.httpStatus(response.statusCode)
        }
        return data
    }

    private static func makeURL(base: URL, path: String) -> URL? {
        URL(string: base.absoluteString + path)
    }

    private static func escapePathComponent(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: pathCharacters) ?? value
    }

    private static let defaultTransport: ClashHTTPTransport = { request in
        let configuration = URLSessionConfiguration.ephemeral
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 2
        configuration.timeoutIntervalForResource = 2
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let (data, response) = try await session.data(for: request)
        guard let response = response as? HTTPURLResponse else { throw ControllerError.invalidHTTPResponse }
        return (data, response)
    }
}
