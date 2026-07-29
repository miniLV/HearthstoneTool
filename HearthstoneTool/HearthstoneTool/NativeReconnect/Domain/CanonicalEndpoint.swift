import Foundation
import Network

public enum TransportProtocol: String, Codable, Hashable, Sendable {
    case tcp
}

public struct CanonicalEndpoint: Codable, Equatable, Hashable, Sendable {
    public let address: String
    public let port: UInt16
    public let transport: TransportProtocol

    public static func parse(
        address: String,
        port: String,
        transport: TransportProtocol = .tcp
    ) -> CanonicalEndpoint? {
        guard transport == .tcp,
              !address.isEmpty,
              address == address.trimmingCharacters(in: .whitespacesAndNewlines),
              !address.contains(where: \Character.isWhitespace),
              !port.isEmpty,
              port.allSatisfy(Self.isASCIIDigit),
              let portValue = UInt16(port),
              portValue > 0 else {
            return nil
        }

        if let ipv4 = canonicalIPv4(address) {
            return CanonicalEndpoint(address: ipv4, port: portValue, transport: transport)
        }

        guard !address.contains("%"),
              !address.contains("["),
              !address.contains("]"),
              let ipv6 = IPv6Address(address) else {
            return nil
        }

        let bytes = Array(ipv6.rawValue)
        let canonicalAddress: String
        if bytes.count == 16,
           bytes[0..<10].allSatisfy({ $0 == 0 }),
           bytes[10] == 0xff,
           bytes[11] == 0xff {
            canonicalAddress = bytes[12...].map(String.init).joined(separator: ".")
        } else {
            canonicalAddress = String(describing: ipv6)
        }
        return CanonicalEndpoint(address: canonicalAddress, port: portValue, transport: transport)
    }

    private static func canonicalIPv4(_ address: String) -> String? {
        let octets = address.split(separator: ".", omittingEmptySubsequences: false)
        guard octets.count == 4 else { return nil }

        var values: [String] = []
        values.reserveCapacity(4)
        for octet in octets {
            guard !octet.isEmpty,
                  octet.allSatisfy(Self.isASCIIDigit),
                  let value = Int(octet),
                  value <= 255 else {
                return nil
            }
            values.append(String(value))
        }
        return values.joined(separator: ".")
    }

    private static func isASCIIDigit(_ character: Character) -> Bool {
        guard let value = character.asciiValue else { return false }
        return (48...57).contains(value)
    }
}
