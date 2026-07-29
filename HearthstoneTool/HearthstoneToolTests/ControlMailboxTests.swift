import Foundation
import Testing
@testable import HearthstoneTool

struct ControlMailboxTests {
    @Test
    func roundTripPreservesTheCompleteMessage() throws {
        let fixture = try MailboxFixture()
        defer { fixture.remove() }
        let issuedAt = Date(timeIntervalSince1970: 1_000)
        let expected = ReconnectControlMessage(
            actionID: UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!,
            sequence: 7,
            issuedAt: issuedAt,
            expiresAt: issuedAt.addingTimeInterval(60),
            phase: .prepare,
            evidenceFingerprint: "sha256:fixture"
        )
        let mailbox = ControlMailbox(directoryURL: fixture.directoryURL, now: { issuedAt })

        try mailbox.write(expected)

        #expect(try mailbox.read() == expected)
    }

    @Test
    func expiredMessagesAreRefusedAndRemainAvailableForInspection() throws {
        let fixture = try MailboxFixture()
        defer { fixture.remove() }
        let now = Date(timeIntervalSince1970: 2_000)
        let message = ReconnectControlMessage(
            actionID: UUID(),
            sequence: 1,
            issuedAt: now.addingTimeInterval(-120),
            expiresAt: now,
            phase: .commit,
            evidenceFingerprint: "sha256:expired"
        )
        let mailbox = ControlMailbox(directoryURL: fixture.directoryURL, now: { now })
        try mailbox.write(message)

        #expect(throws: ControlMailboxError.expired) {
            try mailbox.read()
        }
        #expect(FileManager.default.fileExists(atPath: mailbox.storeURL.path))
    }

    @Test
    func unsupportedSchemaIsReportedBeforePayloadDecoding() throws {
        let fixture = try MailboxFixture()
        defer { fixture.remove() }
        let data = Data(#"{"schemaVersion":99}"#.utf8)
        try data.write(to: fixture.directoryURL.appendingPathComponent(ControlMailbox.messageFileName))
        let mailbox = ControlMailbox(directoryURL: fixture.directoryURL)

        #expect(throws: ControlMailboxError.unsupportedSchema(99)) {
            try mailbox.read()
        }
    }

    @Test
    func corruptJSONIsReportedAsCorruptPayload() throws {
        let fixture = try MailboxFixture()
        defer { fixture.remove() }
        let data = Data("{not-json".utf8)
        try data.write(to: fixture.directoryURL.appendingPathComponent(ControlMailbox.messageFileName))
        let mailbox = ControlMailbox(directoryURL: fixture.directoryURL)

        #expect(throws: ControlMailboxError.corruptPayload) {
            try mailbox.read()
        }
    }

    @Test
    func oneWriteLeavesOneCompleteReadableMessage() throws {
        let fixture = try MailboxFixture()
        defer { fixture.remove() }
        let issuedAt = Date(timeIntervalSince1970: 3_000)
        let message = ReconnectControlMessage(
            actionID: UUID(),
            sequence: 3,
            issuedAt: issuedAt,
            expiresAt: issuedAt.addingTimeInterval(30),
            phase: .result,
            evidenceFingerprint: "sha256:complete"
        )
        let mailbox = ControlMailbox(directoryURL: fixture.directoryURL, now: { issuedAt })

        try mailbox.write(message)

        let storedData = try Data(contentsOf: mailbox.storeURL)
        let decoded = try JSONDecoder.iso8601.decode(ReconnectControlMessage.self, from: storedData)
        #expect(decoded == message)
    }
}

private struct MailboxFixture {
    let directoryURL: URL

    init() throws {
        directoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("ControlMailboxTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }

    func remove() {
        try? FileManager.default.removeItem(at: directoryURL)
    }
}

private extension JSONDecoder {
    static var iso8601: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
