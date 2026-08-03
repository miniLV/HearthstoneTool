import Foundation
import Testing
@testable import HSQuickReconnect

struct ClashControllerClientTests {
    private func endpoint() throws -> ControllerEndpoint {
        try ControllerEndpoint(rawValue: "http://127.0.0.1:9090")
    }

    private func response(_ status: Int = 200) -> HTTPURLResponse {
        HTTPURLResponse(
            url: URL(string: "http://127.0.0.1:9090")!,
            statusCode: status,
            httpVersion: nil,
            headerFields: nil
        )!
    }

    private func json(_ value: String) -> Data { value.data(using: .utf8)! }

    @Test func endpointValidationAndNormalization() throws {
        #expect(try ControllerEndpoint(rawValue: "127.0.0.1:53378").url.absoluteString == "http://127.0.0.1:53378")
        #expect(try ControllerEndpoint(rawValue: "http://LOCALHOST:9090/").url.absoluteString == "http://localhost:9090")
        #expect(try ControllerEndpoint(rawValue: "http://[::1]:9090").url.absoluteString == "http://[::1]:9090")
        for value in [
            "https://127.0.0.1:9090", "http://192.168.0.1:9090", "http://127.0.0.1",
            "http://user:password@127.0.0.1:9090", "http://127.0.0.1:9090?token=x",
            "http://127.0.0.1:9090#fragment", "http://127.0.0.1:9090/api"
        ] {
            do {
                _ = try ControllerEndpoint(rawValue: value)
                Issue.record("accepted invalid endpoint: \(value)")
            } catch { }
        }
    }

    @Test func requestsAndEscapedDeletePath() async throws {
        var requests: [URLRequest] = []
        let validClient = ClashControllerClient(
            configuration: ControllerConfiguration(endpoint: try endpoint(), secret: "controller-secret"),
            transport: { request in
                requests.append(request)
                return (self.json("{\"version\":\"1.0\"}"), self.response())
            }
        )
        _ = try await validClient.validateVersion()
        try await validClient.closeConnection(id: "a/b c")
        #expect(requests[0].httpMethod == "GET")
        #expect(requests[0].url?.path == "/version")
        #expect(requests[0].value(forHTTPHeaderField: "Authorization") == "Bearer controller-secret")
        #expect(requests[1].httpMethod == "DELETE")
        #expect(requests[1].url?.absoluteString == "http://127.0.0.1:9090/connections/a%2Fb%20c")
    }

    @Test func nullConnectionsAndFlexiblePorts() async throws {
        let nullClient = ClashControllerClient(
            configuration: ControllerConfiguration(endpoint: try endpoint()),
            transport: { _ in (self.json("{\"connections\":null}"), self.response()) }
        )
        #expect(try await nullClient.fetchConnections().isEmpty)

        let body = """
        {"connections":[{"id":"1","metadata":{"network":"tcp","netWork":"udp","sourcePort":123,"destinationPort":"443","destinationIP":"1.2.3.4","host":"","process":"Hearthstone"},"upload":"4","download":5,"start":123,"chains":["DIRECT"],"rule":"MATCH","rulePayload":""}]}
        """
        let client = ClashControllerClient(
            configuration: ControllerConfiguration(endpoint: try endpoint()),
            transport: { _ in (self.json(body), self.response()) }
        )
        let connections = try await client.fetchConnections()
        #expect(connections.count == 1)
        #expect(connections[0].metadata.sourcePort == "123")
        #expect(connections[0].metadata.destinationPort == "443")
        #expect(connections[0].upload == 4)
        #expect(connections[0].download == 5)
        #expect(connections[0].start == "123")
        #expect(connections[0].chains == ["DIRECT"])
        #expect(connections[0].routeKind == "direct")
        #expect(connections[0].rule == "MATCH")
    }

    @Test func malformedResponsesAndHTTPFailures() async throws {
        let malformed = ClashControllerClient(
            configuration: ControllerConfiguration(endpoint: try endpoint()),
            transport: { _ in (self.json("{\"connections\":[{\"id\":1}]}"), self.response()) }
        )
        do {
            _ = try await malformed.fetchConnections()
            Issue.record("malformed connection unexpectedly decoded")
        } catch let error as ControllerError {
            #expect(error == .schema("connections"))
        }

        for status in [401, 403, 500] {
            let client = ClashControllerClient(
                configuration: ControllerConfiguration(endpoint: try endpoint()),
                transport: { _ in (Data(), self.response(status)) }
            )
            do {
                _ = try await client.fetchConnections()
                Issue.record("HTTP \(status) unexpectedly succeeded")
            } catch let error as ControllerError {
                if status == 500 { #expect(error == .httpStatus(status)) }
                else { #expect(error == .unauthorized) }
            }
        }
    }

    @Test func emptySecretAndTransportErrorsStaySafe() async throws {
        var authorizationHeader: String?
        let noSecret = ClashControllerClient(
            configuration: ControllerConfiguration(endpoint: try endpoint()),
            transport: { request in
                authorizationHeader = request.value(forHTTPHeaderField: "Authorization")
                return (self.json("{\"version\":\"1.0\"}"), self.response())
            }
        )
        _ = try await noSecret.validateVersion()
        #expect(authorizationHeader == nil)

        let invalidVersion = ClashControllerClient(
            configuration: ControllerConfiguration(endpoint: try endpoint()),
            transport: { _ in (self.json("{}"), self.response()) }
        )
        do {
            _ = try await invalidVersion.validateVersion()
            Issue.record("missing version unexpectedly succeeded")
        } catch let error as ControllerError {
            #expect(error == .schema("version"))
        }

        struct TestTransportError: Error { }
        let failedTransport = ClashControllerClient(
            configuration: ControllerConfiguration(endpoint: try endpoint()),
            transport: { _ in throw TestTransportError() }
        )
        do {
            _ = try await failedTransport.fetchConnections()
            Issue.record("transport failure unexpectedly succeeded")
        } catch let error as ControllerError {
            #expect(error == .transport)
        }

        do {
            try await noSecret.closeConnection(id: "   ")
            Issue.record("blank connection id unexpectedly succeeded")
        } catch let error as ControllerError {
            #expect(error == .schema("connection id"))
        }
    }

    @Test func selectorRequiresLoggedEndpointAndValidatesEveryField() throws {
        func connection(
            id: String = "id",
            network: String? = "tcp",
            type: String? = "tcp",
            sourceIP: String? = "192.168.0.10",
            sourcePort: String? = "54321",
            host: String? = "",
            destinationIP: String? = "1.2.3.4",
            destinationPort: String? = "443",
            process: String? = "Hearthstone",
            processPath: String? = nil,
            chains: [String]? = nil
        ) -> ClashConnection {
            ClashConnection(
                id: id,
                metadata: ClashConnectionMetadata(
                    network: network,
                    type: type,
                    sourceIP: sourceIP,
                    sourcePort: sourcePort,
                    destinationIP: destinationIP,
                    destinationPort: destinationPort,
                    host: host,
                    process: process,
                    processPath: processPath
                ),
                chains: chains
            )
        }

        let loggedEndpoint = try #require(GameServerEndpoint(address: "1.2.3.4", port: "443"))
        let selected = try ConnectionSelector.selectHearthstoneGameConnection(from: [connection()], matching: loggedEndpoint)
        #expect(selected.connection.id == "id")
        #expect(selected.destinationEndpoint == loggedEndpoint)
        #expect(selected.identity.controllerID == "id")
        #expect(selected.identity.network == "tcp")
        #expect(selected.identity.type == "tcp")
        #expect(selected.identity.sourceIPv4Address == "192.168.0.10")
        #expect(selected.identity.sourcePort == 54321)
        #expect(selected.identity.destinationIPv4Address == "1.2.3.4")
        #expect(selected.identity.destinationPort == 443)
        #expect(selected.identity.host == "")

        #expect(try ConnectionSelector.selectHearthstoneGameConnection(
            from: [connection(process: nil, processPath: "/Applications/Hearthstone.app/Contents/MacOS/Hearthstone")],
            matching: loggedEndpoint
        ).connection.id == "id")
        for invalid in [
            connection(processPath: "/tmp/Hearthstone"),
            connection(processPath: " "),
            connection(process: " Hearthstone "),
            connection(host: nil),
            connection(network: "udp"),
            connection(id: ""),
            connection(sourceIP: nil),
            connection(sourceIP: "garbage"),
            connection(sourceIP: "2001:db8::1"),
            connection(sourcePort: " "),
            connection(sourcePort: "x"),
            connection(sourcePort: "0"),
            connection(sourcePort: "65536"),
            connection(destinationIP: nil),
            connection(destinationIP: "garbage"),
            connection(destinationIP: "300.1.2.3"),
            connection(destinationIP: "2001:db8::1"),
            connection(destinationIP: "[1.2.3.4]"),
            connection(destinationPort: " "),
            connection(destinationPort: "x"),
            connection(destinationPort: "0"),
            connection(destinationPort: "65536")
        ] {
            #expect((try? ConnectionSelector.selectHearthstoneGameConnection(from: [invalid], matching: loggedEndpoint)) == nil)
        }

        let normalized = try ConnectionSelector.selectHearthstoneGameConnection(
            from: [connection(network: " TCP ", type: " UDP ")],
            matching: loggedEndpoint
        )
        #expect(normalized.identity.network == "tcp")
        #expect(normalized.identity.type == "udp")

        let differentEndpoint = try #require(GameServerEndpoint(address: "5.6.7.8", port: "443"))
        let disambiguated = try ConnectionSelector.selectHearthstoneGameConnection(
            from: [connection(id: "first"), connection(id: "second", destinationIP: "5.6.7.8")],
            matching: differentEndpoint
        )
        #expect(disambiguated.connection.id == "second")

        do {
            _ = try ConnectionSelector.selectHearthstoneGameConnection(
                from: [connection(), connection(id: "id2")],
                matching: loggedEndpoint
            )
            Issue.record("ambiguous selector unexpectedly succeeded")
        } catch let error as ConnectionSelectorError {
            #expect(error == .ambiguous(2))
        }

        do {
            _ = try ConnectionSelector.selectHearthstoneGameConnection(
                from: [connection(destinationIP: "5.6.7.8")],
                matching: loggedEndpoint
            )
            Issue.record("missing endpoint match unexpectedly succeeded")
        } catch let error as ConnectionSelectorError {
            #expect(error == .noCandidate)
        }

        let nonDefaultPort = try #require(GameServerEndpoint(address: "1.2.3.4", port: "8443"))
        #expect(try ConnectionSelector.selectHearthstoneGameConnection(
            from: [connection(destinationPort: "8443")], matching: nonDefaultPort
        ).identity.destinationPort == 8443)
    }

    @Test func selectedIdentityOnlyContainsStableFields() throws {
        let endpoint = try #require(GameServerEndpoint(address: "1.2.3.4", port: "443"))
        func connection(
            id: String = "id",
            network: String? = "tcp",
            type: String? = "tls",
            sourceIP: String? = "192.168.0.10",
            sourcePort: String? = "54321",
            destinationIP: String? = "1.2.3.4",
            destinationPort: String? = "443",
            host: String? = "",
            process: String? = "Hearthstone",
            processPath: String? = nil,
            upload: Int64? = nil,
            download: Int64? = nil,
            start: String? = nil,
            chains: [String]? = nil,
            rule: String? = nil,
            rulePayload: String? = nil
        ) -> ClashConnection {
            ClashConnection(
                id: id,
                metadata: ClashConnectionMetadata(
                    network: network,
                    type: type,
                    sourceIP: sourceIP,
                    sourcePort: sourcePort,
                    destinationIP: destinationIP,
                    destinationPort: destinationPort,
                    host: host,
                    process: process,
                    processPath: processPath
                ),
                upload: upload,
                download: download,
                start: start,
                chains: chains,
                rule: rule,
                rulePayload: rulePayload
            )
        }

        let base = try ConnectionSelector.selectHearthstoneGameConnection(from: [connection()], matching: endpoint).identity
        func changed(
            controllerID: String? = nil,
            network: String? = nil,
            type: String?? = nil,
            sourceIPv4Address: String? = nil,
            sourcePort: UInt16? = nil,
            destinationIPv4Address: String? = nil,
            destinationPort: UInt16? = nil,
            host: String? = nil,
            processName: String?? = nil,
            processPath: String?? = nil
        ) -> SelectedConnectionIdentity {
            SelectedConnectionIdentity(
                controllerID: controllerID ?? base.controllerID,
                network: network ?? base.network,
                type: type ?? base.type,
                sourceIPv4Address: sourceIPv4Address ?? base.sourceIPv4Address,
                sourcePort: sourcePort ?? base.sourcePort,
                destinationIPv4Address: destinationIPv4Address ?? base.destinationIPv4Address,
                destinationPort: destinationPort ?? base.destinationPort,
                host: host ?? base.host,
                processName: processName ?? base.processName,
                processPath: processPath ?? base.processPath
            )
        }

        #expect(base != changed(controllerID: "other"))
        #expect(base != changed(network: "udp"))
        #expect(base != changed(type: "other"))
        #expect(base != changed(sourceIPv4Address: "192.168.0.11"))
        #expect(base != changed(sourcePort: 54322))
        #expect(base != changed(destinationIPv4Address: "1.2.3.5"))
        #expect(base != changed(destinationPort: 8443))
        #expect(base != changed(host: "other"))
        #expect(base != changed(processName: "Other"))
        #expect(base != changed(processPath: "/other/path"))

        let volatile = connection(upload: 10, download: 20, start: "later", chains: ["DIRECT"], rule: "MATCH", rulePayload: "payload")
        let volatileIdentity = try ConnectionSelector.selectHearthstoneGameConnection(from: [volatile], matching: endpoint).identity
        #expect(base == volatileIdentity)

    }

    @Test func diagnosticSummaryRedactsIdentityAndAddresses() {
        let connection = ClashConnection(
            id: "controller-secret-id",
            metadata: ClashConnectionMetadata(
                network: "tcp",
                sourceIP: "192.168.0.10",
                sourcePort: "54321",
                destinationIP: "1.2.3.4",
                destinationPort: "443",
                host: "",
                process: "Hearthstone"
            )
        )
        let summary = connection.diagnosticSummary
        #expect(!summary.contains("controller-secret-id"))
        #expect(!summary.contains("192.168.0.10"))
        #expect(!summary.contains("1.2.3.4"))
        #expect(summary.contains("IPv4:54321"))
        #expect(summary.contains("IPv4:443"))
    }
}
