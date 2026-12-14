// SPDX-License-Identifier: MIT

import XCTest
@testable import WireGuardKit

final class PacketTunnelSettingsGeneratorTests: XCTestCase {
    private static let privateKey = "YAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk="
    private static let gatewayA = "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg="
    private static let gatewayB = "TrMvSoP4jYQlY6RIzBgbssQqY3vxI2Pi+y71lOWWXX0="

    private func generator(
        address: String = "10.182.0.7/32",
        dns: String = "10.182.0.1",
        mtu: String = "1280",
        peerKey: String = gatewayA,
        endpoint: String = "203.0.113.10:51820",
        allowedIPs: String = "0.0.0.0/0, ::/0"
    ) throws -> PacketTunnelSettingsGenerator {
        let config = """
        [Interface]
        PrivateKey = \(Self.privateKey)
        Address = \(address)
        DNS = \(dns)
        MTU = \(mtu)

        [Peer]
        PublicKey = \(peerKey)
        AllowedIPs = \(allowedIPs)
        Endpoint = \(endpoint)
        PersistentKeepalive = 25
        """
        let tunnelConfiguration = try TunnelConfiguration(fromWgQuickConfig: config)
        return PacketTunnelSettingsGenerator(
            tunnelConfiguration: tunnelConfiguration,
            resolvedEndpoints: tunnelConfiguration.peers.map { $0.endpoint }
        )
    }

    func testAnotherGatewayKeepsTheNetworkSettings() throws {
        let current = try generator()
        let next = try generator(peerKey: Self.gatewayB, endpoint: "198.51.100.20:51820")

        XCTAssertTrue(next.hasSameNetworkSettings(as: current))
    }

    func testAnotherInterfaceAddressChangesTheNetworkSettings() throws {
        let current = try generator()
        let next = try generator(address: "10.183.0.9/32", peerKey: Self.gatewayB)

        XCTAssertFalse(next.hasSameNetworkSettings(as: current))
    }

    func testAnotherResolverChangesTheNetworkSettings() throws {
        let current = try generator()
        let next = try generator(dns: "10.183.0.1", peerKey: Self.gatewayB)

        XCTAssertFalse(next.hasSameNetworkSettings(as: current))
    }

    func testAnotherMTUChangesTheNetworkSettings() throws {
        let current = try generator()
        let next = try generator(mtu: "1420", peerKey: Self.gatewayB)

        XCTAssertFalse(next.hasSameNetworkSettings(as: current))
    }

    func testOtherAllowedIPsChangeTheNetworkSettings() throws {
        let current = try generator()
        let next = try generator(peerKey: Self.gatewayB, allowedIPs: "0.0.0.0/0")

        XCTAssertFalse(next.hasSameNetworkSettings(as: current))
    }

    func testOtherAllowedIPsKeepTheNetworkSettingsWhenTheRoutesStay() throws {
        let current = try generator()
        let next = try generator(peerKey: Self.gatewayB, allowedIPs: "0.0.0.0/0")

        XCTAssertTrue(next.hasSameNetworkSettings(as: current, keepingRoutes: true))
    }

    func testAnotherResolverChangesTheNetworkSettingsEvenWhenTheRoutesStay() throws {
        let current = try generator()
        let next = try generator(dns: "10.183.0.1", peerKey: Self.gatewayB)

        XCTAssertFalse(next.hasSameNetworkSettings(as: current, keepingRoutes: true))
    }
}
