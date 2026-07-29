import Foundation

/// The phase of a reconnect command as it moves through the app/provider
/// handshake.
public enum ReconnectControlPhase: String, Codable, Equatable, Sendable {
    case prepare
    case commit
    case result
}

/// A versioned, expiring command or result exchanged through the reconnect
/// mailbox.
public struct ReconnectControlMessage: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    public let actionID: UUID
    public let sequence: UInt64
    public let issuedAt: Date
    public let expiresAt: Date
    public let phase: ReconnectControlPhase
    public let evidenceFingerprint: String

    public init(
        actionID: UUID,
        sequence: UInt64,
        issuedAt: Date,
        expiresAt: Date,
        phase: ReconnectControlPhase,
        evidenceFingerprint: String,
        schemaVersion: Int = ReconnectControlMessage.currentSchemaVersion
    ) {
        self.schemaVersion = schemaVersion
        self.actionID = actionID
        self.sequence = sequence
        self.issuedAt = issuedAt
        self.expiresAt = expiresAt
        self.phase = phase
        self.evidenceFingerprint = evidenceFingerprint
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case actionID
        case sequence
        case issuedAt
        case expiresAt
        case phase
        case evidenceFingerprint
    }
}

public enum ControlMailboxError: Error, Equatable, Sendable {
    case missing
    case expired
    case unsupportedSchema(Int)
    case corruptPayload
    case invalidMessage(String)
    case storageFailure(String)
}

/// A small file-backed mailbox for the app/provider reconnect seam.
///
/// The directory is deliberately injected. Production code can pass its
/// private App Group directory while tests use an isolated temporary folder.
public final class ControlMailbox {
    public static let messageFileName = "reconnect-control.json"

    private let directoryURL: URL
    private let messageURL: URL
    private let fileManager: FileManager
    private let now: () -> Date

    public init(
        directoryURL: URL,
        fileManager: FileManager = .default,
        now: @escaping () -> Date = { Date() }
    ) {
        self.directoryURL = directoryURL
        self.messageURL = directoryURL.appendingPathComponent(Self.messageFileName, isDirectory: false)
        self.fileManager = fileManager
        self.now = now
    }

    public var storeURL: URL { messageURL }

    /// Atomically publishes one complete message. A previous message is
    /// replaced as a single filesystem operation; it is never deleted as a
    /// side effect of reading.
    public func write(_ message: ReconnectControlMessage) throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]

        let data: Data
        do {
            data = try encoder.encode(message)
        } catch {
            throw ControlMailboxError.invalidMessage(error.localizedDescription)
        }

        do {
            try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        } catch {
            throw ControlMailboxError.storageFailure(error.localizedDescription)
        }

        let temporaryURL = directoryURL.appendingPathComponent(
            ".\(Self.messageFileName).\(UUID().uuidString).tmp",
            isDirectory: false
        )
        defer { try? fileManager.removeItem(at: temporaryURL) }

        do {
            try data.write(to: temporaryURL, options: [.atomic])

            if fileManager.fileExists(atPath: messageURL.path) {
                _ = try fileManager.replaceItemAt(
                    messageURL,
                    withItemAt: temporaryURL,
                    backupItemName: nil,
                    options: [.usingNewMetadataOnly]
                )
            } else {
                // Moving a fully written temporary file into place is an
                // atomic rename on the same filesystem. If another writer
                // won the first-install race, replace its file and retry.
                do {
                    try fileManager.moveItem(at: temporaryURL, to: messageURL)
                } catch {
                    if fileManager.fileExists(atPath: messageURL.path) {
                        _ = try fileManager.replaceItemAt(
                            messageURL,
                            withItemAt: temporaryURL,
                            backupItemName: nil,
                            options: [.usingNewMetadataOnly]
                        )
                    } else {
                        throw error
                    }
                }
            }
        } catch let error as ControlMailboxError {
            throw error
        } catch {
            throw ControlMailboxError.storageFailure(error.localizedDescription)
        }
    }

    /// Reads and validates the current mailbox message. The file remains in
    /// place after a successful read and after an expiration/schema refusal.
    public func read() throws -> ReconnectControlMessage {
        guard fileManager.fileExists(atPath: messageURL.path) else {
            throw ControlMailboxError.missing
        }

        let data: Data
        do {
            data = try Data(contentsOf: messageURL, options: [.mappedIfSafe])
        } catch {
            throw ControlMailboxError.corruptPayload
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let schema: SchemaEnvelope
        do {
            schema = try decoder.decode(SchemaEnvelope.self, from: data)
        } catch {
            throw ControlMailboxError.corruptPayload
        }
        guard schema.schemaVersion == ReconnectControlMessage.currentSchemaVersion else {
            throw ControlMailboxError.unsupportedSchema(schema.schemaVersion)
        }

        let message: ReconnectControlMessage
        do {
            message = try decoder.decode(ReconnectControlMessage.self, from: data)
        } catch {
            throw ControlMailboxError.corruptPayload
        }

        guard message.expiresAt > now() else {
            throw ControlMailboxError.expired
        }

        return message
    }

    private struct SchemaEnvelope: Decodable {
        let schemaVersion: Int
    }
}
