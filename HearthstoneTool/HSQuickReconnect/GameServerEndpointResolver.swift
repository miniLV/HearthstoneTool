import Foundation

struct GameServerEndpoint: Equatable, Sendable {
    let ipv4Address: String
    let port: UInt16

    init?(address: String, port: String) {
        let octets = address.split(separator: ".", omittingEmptySubsequences: false)
        guard octets.count == 4 else { return nil }

        var canonicalOctets: [String] = []
        canonicalOctets.reserveCapacity(4)
        for octet in octets {
            guard !octet.isEmpty, octet.allSatisfy(Self.isASCIIDigit),
                  let value = Int(octet), value >= 0, value <= 255 else {
                return nil
            }
            canonicalOctets.append(String(value))
        }

        guard !port.isEmpty, port.allSatisfy(Self.isASCIIDigit),
              let value = UInt16(port), value > 0 else {
            return nil
        }

        ipv4Address = canonicalOctets.joined(separator: ".")
        self.port = value
    }

    var redactedDescription: String { "IPv4:\(port)" }

    private static func isASCIIDigit(_ character: Character) -> Bool {
        character.asciiValue.map { $0 >= 48 && $0 <= 57 } ?? false
    }
}

struct GameServerEndpointEvidence: Equatable, Sendable {
    let endpoint: GameServerEndpoint
    let sourceLogURL: URL
}

enum GameServerEndpointResolverError: Error, Equatable, CustomStringConvertible {
    case noCandidate
    case metadataUnavailable
    case unreadableLog
    case ambiguousCandidates
    case markerNotFound
    case malformedEndpoint

    var description: String {
        switch self {
        case .noCandidate:
            return "No qualifying game server log was found."
        case .metadataUnavailable:
            return "A game server log did not provide usable file metadata."
        case .unreadableLog:
            return "A qualifying game server log could not be read."
        case .ambiguousCandidates:
            return "Multiple equally recent game server logs were found."
        case .markerNotFound:
            return "The selected game server log did not contain a usable marker."
        case .malformedEndpoint:
            return "The selected game server log contained an invalid endpoint."
        }
    }
}

struct GameServerEndpointResolver {
    let logsRootURL: URL

    private static let gameServerDirectoryPrefix = "Hearthstone_"
    private static let logFileName = "GameNetLogger.log"
    private static let marker = "Network.GotoGameServe() - address="
    private static let upperBoundGrace: TimeInterval = 2.0

    /// Pure metadata check kept separate so timestamp-boundary behavior can be tested exactly.
    static func metadataQualifies(
        creationDate: Date?,
        contentModificationDate: Date?,
        processLaunchDate: Date,
        now: Date
    ) -> Bool {
        guard let creationDate, let contentModificationDate else { return false }
        let upperBound = now.addingTimeInterval(upperBoundGrace)
        return creationDate >= processLaunchDate &&
            contentModificationDate >= processLaunchDate &&
            creationDate <= upperBound &&
            contentModificationDate <= upperBound
    }

    func resolve(processLaunchDate: Date, now: Date = Date()) throws -> GameServerEndpointEvidence {
        let fileManager = FileManager.default
        let children: [URL]
        do {
            children = try fileManager.contentsOfDirectory(
                at: logsRootURL,
                includingPropertiesForKeys: nil,
                options: []
            )
        } catch {
            throw GameServerEndpointResolverError.noCandidate
        }

        var candidates: [Candidate] = []
        var sawMetadataUnavailable = false
        var sawUnreadable = false

        for child in children where child.lastPathComponent.hasPrefix(Self.gameServerDirectoryPrefix) {
            let logURL = child.appendingPathComponent(Self.logFileName, isDirectory: false)
            guard fileManager.isReadableFile(atPath: logURL.path) else {
                sawUnreadable = true
                continue
            }

            let attributes: [FileAttributeKey: Any]
            do {
                attributes = try fileManager.attributesOfItem(atPath: logURL.path)
            } catch {
                sawMetadataUnavailable = true
                continue
            }

            guard attributes[.type] as? FileAttributeType == .typeRegular else {
                sawUnreadable = true
                continue
            }
            guard let creationDate = attributes[.creationDate] as? Date,
                  let modificationDate = attributes[.modificationDate] as? Date else {
                sawMetadataUnavailable = true
                continue
            }
            guard Self.metadataQualifies(
                creationDate: creationDate,
                contentModificationDate: modificationDate,
                processLaunchDate: processLaunchDate,
                now: now
            ) else {
                continue
            }

            candidates.append(Candidate(url: logURL, creationDate: creationDate))
        }

        guard let newestCreationDate = candidates.map(\.creationDate).max() else {
            if sawMetadataUnavailable { throw GameServerEndpointResolverError.metadataUnavailable }
            if sawUnreadable { throw GameServerEndpointResolverError.unreadableLog }
            throw GameServerEndpointResolverError.noCandidate
        }
        let newest = candidates.filter { $0.creationDate == newestCreationDate }
        guard newest.count == 1, let selected = newest.first else {
            throw GameServerEndpointResolverError.ambiguousCandidates
        }

        let contents: String
        do {
            contents = try String(contentsOf: selected.url, encoding: .utf8)
        } catch {
            throw GameServerEndpointResolverError.unreadableLog
        }

        guard let markerRange = contents.range(of: Self.marker, options: .backwards) else {
            throw GameServerEndpointResolverError.markerNotFound
        }
        let suffix = contents[markerRange.upperBound...]
        let lineEnd = suffix.firstIndex(where: { $0 == "\n" || $0 == "\r" }) ?? suffix.endIndex
        let markerLine = suffix[..<lineEnd]
        guard let tokenEnd = markerLine.firstIndex(of: ",") else {
            throw GameServerEndpointResolverError.malformedEndpoint
        }
        let token = markerLine[..<tokenEnd].trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = token.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2,
              let endpoint = GameServerEndpoint(address: String(parts[0]), port: String(parts[1])) else {
            throw GameServerEndpointResolverError.malformedEndpoint
        }

        return GameServerEndpointEvidence(endpoint: endpoint, sourceLogURL: selected.url)
    }

    private struct Candidate {
        let url: URL
        let creationDate: Date
    }
}
