// SPDX-License-Identifier: MIT

import XCTest
import WireGuardKit

final class WireGuardProviderMessageTests: XCTestCase {
    func testRuntimeConfigurationIsTheSingleZeroByte() {
        XCTAssertEqual(WireGuardProviderMessage.runtimeConfiguration.data, Data([0]))
        XCTAssertEqual(WireGuardProviderMessage(data: Data([0])), .runtimeConfiguration)
    }

    func testUpdateCarriesTheConfiguration() {
        let config = "[Interface]\nPrivateKey = abc\n"
        let data = WireGuardProviderMessage.update(wgQuickConfig: config).data

        XCTAssertEqual(data.first, 1)
        XCTAssertEqual(WireGuardProviderMessage(data: data), .update(wgQuickConfig: config))
    }

    func testUnknownMessagesAreNotRead() {
        XCTAssertNil(WireGuardProviderMessage(data: Data()))
        XCTAssertNil(WireGuardProviderMessage(data: Data([0, 0])))
        XCTAssertNil(WireGuardProviderMessage(data: Data([7])))
        XCTAssertNil(WireGuardProviderMessage(data: Data([1, 0xff])))
    }

    func testUpdateReplyRoundTrips() {
        XCTAssertEqual(WireGuardUpdateReply(data: WireGuardUpdateReply.updated.data), .updated)
        XCTAssertEqual(
            WireGuardUpdateReply(data: WireGuardUpdateReply.failed("no route").data),
            .failed("no route")
        )
    }

    func testUnreadableUpdateReplyIsNotRead() {
        XCTAssertNil(WireGuardUpdateReply(data: Data()))
        XCTAssertNil(WireGuardUpdateReply(data: Data([9])))
    }
}
