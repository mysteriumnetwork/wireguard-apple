// SPDX-License-Identifier: MIT

import XCTest
@testable import WireGuardKit

final class PacketTunnelSettingsGeneratorTests: XCTestCase {
    private static let privateKey = "YAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk="
    private static let gatewayA = "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg="
    private static let gatewayB = "TrMvSoP4jYQlY6RIzBgbssQqY3vxI2Pi+y71lOWWXX0="

    private func configuration(
        address: String = "10.182.0.7/32",
        dns: String = "10.182.0.1",
        mtu: String = "1280",
        peerKey: String = gatewayA,
        endpoint: String = "203.0.113.10:51820",
        allowedIPs: String = "0.0.0.0/0, ::/0"
    ) throws -> TunnelConfiguration {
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
        return try TunnelConfiguration(fromWgQuickConfig: config)
    }

    private func generator(
        address: String = "10.182.0.7/32",
        dns: String = "10.182.0.1",
        mtu: String = "1280",
        peerKey: String = gatewayA,
        endpoint: String = "203.0.113.10:51820",
        allowedIPs: String = "0.0.0.0/0, ::/0",
        routedIPs: [IPAddressRange]? = nil
    ) throws -> PacketTunnelSettingsGenerator {
        let tunnelConfiguration = try configuration(
            address: address, dns: dns, mtu: mtu, peerKey: peerKey, endpoint: endpoint, allowedIPs: allowedIPs
        )
        return PacketTunnelSettingsGenerator(
            tunnelConfiguration: tunnelConfiguration,
            resolvedEndpoints: tunnelConfiguration.peers.map { $0.endpoint },
            routedIPs: routedIPs
        )
    }

    private func ipv4Routes(_ generator: PacketTunnelSettingsGenerator) -> [String] {
        let routes = generator.generateNetworkSettings().ipv4Settings?.includedRoutes ?? []
        return routes.map { "\($0.destinationAddress)/\($0.destinationSubnetMask)" }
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
        let next = try generator(peerKey: Self.gatewayB, allowedIPs: "0.0.0.0/0", routedIPs: current.routedIPs)

        XCTAssertTrue(next.hasSameNetworkSettings(as: current))
    }

    func testAnotherResolverChangesTheNetworkSettingsEvenWhenTheRoutesStay() throws {
        let current = try generator()
        let next = try generator(dns: "10.183.0.1", peerKey: Self.gatewayB, routedIPs: current.routedIPs)

        XCTAssertFalse(next.hasSameNetworkSettings(as: current))
    }

    func testKeptRoutesAreTheOnesAppliedWithOtherNetworkSettings() throws {
        let current = try generator(allowedIPs: "0.0.0.0/0")
        let next = try generator(dns: "10.183.0.1", allowedIPs: "10.0.0.0/8", routedIPs: current.routedIPs)

        XCTAssertTrue(ipv4Routes(next).contains("0.0.0.0/0.0.0.0"))
        XCTAssertFalse(ipv4Routes(next).contains("10.0.0.0/255.0.0.0"))
    }

    func testRoutesKeptEarlierAreComparedAsInstalled() throws {
        let current = try generator(allowedIPs: "0.0.0.0/0")
        let kept = try generator(allowedIPs: "10.0.0.0/8", routedIPs: current.routedIPs)
        let next = try generator(allowedIPs: "10.0.0.0/8")

        XCTAssertFalse(next.hasSameNetworkSettings(as: kept))
    }

    func testLaterChangesToTheCallersConfigurationDoNotReachIt() throws {
        let tunnelConfiguration = try configuration()
        let endpoints = tunnelConfiguration.peers.map { $0.endpoint }
        let current = PacketTunnelSettingsGenerator(tunnelConfiguration: tunnelConfiguration, resolvedEndpoints: endpoints)
        tunnelConfiguration.interface.dns = [DNSServer(from: "10.183.0.1")!]
        let next = PacketTunnelSettingsGenerator(tunnelConfiguration: tunnelConfiguration, resolvedEndpoints: endpoints)

        XCTAssertFalse(next.hasSameNetworkSettings(as: current))
    }

    func testAConfigurationWithoutPeersStillReplacesThePeers() throws {
        let interface = try configuration().interface
        let tunnelConfiguration = TunnelConfiguration(name: nil, interface: interface, peers: [])
        let peerless = PacketTunnelSettingsGenerator(tunnelConfiguration: tunnelConfiguration, resolvedEndpoints: [])

        XCTAssertTrue(peerless.uapiConfiguration().0.contains("replace_peers=true\n"))
    }
}
