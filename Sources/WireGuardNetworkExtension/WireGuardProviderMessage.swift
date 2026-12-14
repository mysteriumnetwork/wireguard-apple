// SPDX-License-Identifier: MIT

import Foundation

/// What an app can ask a running `WireGuardTunnelProvider` through `sendProviderMessage`.
public enum WireGuardProviderMessage: Equatable {
    /// The runtime configuration, answered as UAPI text.
    case runtimeConfiguration

    /// Replace the running tunnel's configuration with this wg-quick one, answered with a
    /// `WireGuardUpdateReply`. A provider from before this message answers nothing.
    case update(wgQuickConfig: String)

    private static let runtimeConfigurationByte: UInt8 = 0
    private static let updateByte: UInt8 = 1

    public init?(data: Data) {
        if data.count == 1, data.first == Self.runtimeConfigurationByte {
            self = .runtimeConfiguration
        } else if data.first == Self.updateByte, let config = String(data: data.dropFirst(), encoding: .utf8) {
            self = .update(wgQuickConfig: config)
        } else {
            return nil
        }
    }

    public var data: Data {
        switch self {
        case .runtimeConfiguration:
            return Data([Self.runtimeConfigurationByte])
        case .update(let wgQuickConfig):
            return Data([Self.updateByte]) + Data(wgQuickConfig.utf8)
        }
    }
}

/// The answer to `WireGuardProviderMessage.update`.
public enum WireGuardUpdateReply: Equatable {
    /// The tunnel runs on the new configuration. No handshake has happened yet.
    case updated

    /// The configuration was not applied, or only in part: the tunnel may carry nothing.
    case failed(String)

    private static let updatedByte: UInt8 = 0
    private static let failedByte: UInt8 = 1

    public init?(data: Data) {
        if data.count == 1, data.first == Self.updatedByte {
            self = .updated
        } else if data.first == Self.failedByte, let reason = String(data: data.dropFirst(), encoding: .utf8) {
            self = .failed(reason)
        } else {
            return nil
        }
    }

    public var data: Data {
        switch self {
        case .updated:
            return Data([Self.updatedByte])
        case .failed(let reason):
            return Data([Self.failedByte]) + Data(reason.utf8)
        }
    }
}
