import Foundation
import Testing
@testable import HSQuickReconnect

struct GameServerEndpointResolverTests {
    @Test func endpointValidationCanonicalizesIPv4AndAcceptsNonDefaultPort() {
        let endpoint = GameServerEndpoint(address: "001.002.003.004", port: "443")
        #expect(endpoint?.ipv4Address == "1.2.3.4")
        #expect(endpoint?.port == 443)
        #expect(endpoint?.redactedDescription == "IPv4:443")
        #expect(GameServerEndpoint(address: "1.2.3.4", port: "0") == nil)
        #expect(GameServerEndpoint(address: "1.2.3.4", port: "65536") == nil)
        #expect(GameServerEndpoint(address: "1.2.3.4 ", port: "443") == nil)
        #expect(GameServerEndpoint(address: "1.2.3.4", port: " 443") == nil)
        #expect(GameServerEndpoint(address: "1.2.3.4", port: "3724") != nil)
    }

    @Test func resolverUsesLastMarker() throws {
        let root = try TemporaryLogTree()
        defer { root.remove() }
        let launch = Date(timeIntervalSince1970: 1_000)
        let log = try root.addLog(
            name: "Hearthstone_1",
            contents: "Network.GotoGameServe() - address=1.1.1.1:1, old\nNetwork.GotoGameServe() - address=010.000.000.002:6553, new"
        )
        try root.setDates(log, date: launch.addingTimeInterval(1))

        let evidence = try GameServerEndpointResolver(logsRootURL: root.url)
            .resolve(processLaunchDate: launch, now: launch.addingTimeInterval(1))
        #expect(evidence.endpoint == GameServerEndpoint(address: "10.0.0.2", port: "6553"))
    }

    @Test func malformedLastMarkerHostnamesIPv6AndBadPortsFailSanitized() throws {
        let cases = [
            "Network.GotoGameServe() - address=1.2.3.4:443, valid\nNetwork.GotoGameServe() - address=bad, last",
            "Network.GotoGameServe() - address=1.2.3.4:443",
            "Network.GotoGameServe() - address=example.com:443, last",
            "Network.GotoGameServe() - address=2001:db8::1:443, last",
            "Network.GotoGameServe() - address=1.2.3.4:0, last",
            "Network.GotoGameServe() - address=1.2.3.4:65536, last",
            "Network.GotoGameServe() - address=1.2.3.4:abc, last"
        ]
        let launch = Date(timeIntervalSince1970: 2_000)
        for (index, contents) in cases.enumerated() {
            let root = try TemporaryLogTree()
            let log = try root.addLog(name: "Hearthstone_\(index)", contents: contents)
            try root.setDates(log, date: launch.addingTimeInterval(1))
            defer { root.remove() }

            do {
                _ = try GameServerEndpointResolver(logsRootURL: root.url)
                    .resolve(processLaunchDate: launch, now: launch.addingTimeInterval(1))
                Issue.record("invalid endpoint unexpectedly resolved")
            } catch let error as GameServerEndpointResolverError {
                #expect(error == .malformedEndpoint || error == .markerNotFound)
                #expect(!error.description.contains("1.2.3.4"))
                #expect(!error.description.contains("example.com"))
            }
        }
    }

    @Test func metadataBoundsAreInclusiveAndRejectOutsideDates() {
        let launch = Date(timeIntervalSince1970: 3_000)
        let now = launch.addingTimeInterval(10)
        #expect(GameServerEndpointResolver.metadataQualifies(
            creationDate: now.addingTimeInterval(2),
            contentModificationDate: now.addingTimeInterval(2),
            processLaunchDate: launch,
            now: now
        ))
        #expect(!GameServerEndpointResolver.metadataQualifies(
            creationDate: now.addingTimeInterval(2.001),
            contentModificationDate: now,
            processLaunchDate: launch,
            now: now
        ))
        #expect(!GameServerEndpointResolver.metadataQualifies(
            creationDate: launch.addingTimeInterval(-0.001),
            contentModificationDate: launch,
            processLaunchDate: launch,
            now: now
        ))
        #expect(!GameServerEndpointResolver.metadataQualifies(
            creationDate: nil,
            contentModificationDate: now,
            processLaunchDate: launch,
            now: now
        ))
    }

    @Test func resolvesNewestQualifyingDirectChildInTemporaryTree() throws {
        let root = try TemporaryLogTree()
        defer { root.remove() }
        let launch = Date(timeIntervalSince1970: 4_000)
        let oldLog = try root.addLog(name: "Hearthstone_old", contents: "Network.GotoGameServe() - address=1.1.1.1:1111,")
        let newLog = try root.addLog(name: "Hearthstone_new", contents: "Network.GotoGameServe() - address=2.2.2.2:2222,")
        try root.setDates(oldLog, date: launch.addingTimeInterval(1))
        try root.setDates(newLog, date: launch.addingTimeInterval(2))

        let evidence = try GameServerEndpointResolver(logsRootURL: root.url)
            .resolve(processLaunchDate: launch, now: launch.addingTimeInterval(2))
        #expect(evidence.endpoint == GameServerEndpoint(address: "2.2.2.2", port: "2222"))
        #expect(evidence.sourceLogURL.lastPathComponent == "GameNetLogger.log")
    }

    @Test func equallyNewCurrentSessionLogsFailClosed() throws {
        let root = try TemporaryLogTree()
        defer { root.remove() }
        let launch = Date(timeIntervalSince1970: 4_500)
        let first = try root.addLog(
            name: "Hearthstone_first",
            contents: "Network.GotoGameServe() - address=1.1.1.1:1111,"
        )
        let second = try root.addLog(
            name: "Hearthstone_second",
            contents: "Network.GotoGameServe() - address=2.2.2.2:2222,"
        )
        let sameDate = launch.addingTimeInterval(1)
        try root.setDates(first, date: sameDate)
        try root.setDates(second, date: sameDate)

        do {
            _ = try GameServerEndpointResolver(logsRootURL: root.url)
                .resolve(processLaunchDate: launch, now: sameDate)
            Issue.record("equally new logs unexpectedly resolved")
        } catch let error as GameServerEndpointResolverError {
            #expect(error == .ambiguousCandidates)
        }
    }

    @Test func errorsDoNotExposePathsOrSecrets() throws {
        let root = try TemporaryLogTree()
        defer { root.remove() }
        let launch = Date(timeIntervalSince1970: 5_000)
        let secret = "secret-ip-9.8.7.6"
        let log = try root.addLog(name: "Hearthstone_secret", contents: "Network.GotoGameServe() - address=9.8.7.6:443, \(secret)")
        try root.setDates(log, date: launch.addingTimeInterval(-1))

        do {
            _ = try GameServerEndpointResolver(logsRootURL: root.url)
                .resolve(processLaunchDate: launch, now: launch)
            Issue.record("out-of-window candidate unexpectedly resolved")
        } catch {
            let description = String(describing: error)
            #expect(!description.contains(secret))
            #expect(!description.contains("9.8.7.6"))
            #expect(!description.contains(root.url.path))
        }
    }

    private struct TemporaryLogTree {
        let url: URL

        init() throws {
            url = FileManager.default.temporaryDirectory
                .appendingPathComponent("GameServerEndpointResolverTests-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }

        func addLog(name: String, contents: String) throws -> URL {
            let directory = url.appendingPathComponent(name, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
            let log = directory.appendingPathComponent("GameNetLogger.log", isDirectory: false)
            try contents.write(to: log, atomically: true, encoding: .utf8)
            return log
        }

        func setDates(_ log: URL, date: Date) throws {
            try FileManager.default.setAttributes(
                [.creationDate: date, .modificationDate: date],
                ofItemAtPath: log.path
            )
        }

        func remove() {
            try? FileManager.default.removeItem(at: url)
        }
    }
}
