import Foundation
import XCTest
@testable import RainbrookCore

final class EngineIOPacketTests: XCTestCase {
    func testDecodesMultiplePackets() {
        XCTAssertEqual(EngineIOPacket.decodePayload("0{\"sid\":\"s\",\"pingInterval\":25000,\"pingTimeout\":20000}\u{001e}4hello"), [
            .open(EngineIOOpen(sid: "s", pingInterval: 25000, pingTimeout: 20000)), .message("hello")
        ])
        XCTAssertEqual(EngineIOPacket.decodePayload("2\u{001e}3\u{001e}1\u{001e}6"), [.ping, .pong, .close, .noop])
    }

    func testParsesSocketPackets() {
        XCTAssertEqual(SocketIOPacket.parse("40/event,", namespace: "/event"), .connected)
        XCTAssertEqual(SocketIOPacket.parse("40/event,{\"sid\":\"x\"}", namespace: "/event"), .connected)
        XCTAssertEqual(SocketIOPacket.parse("41/event,", namespace: "/event"), .disconnected)
        XCTAssertEqual(SocketIOPacket.parse("44/event,{\"message\":\"x\"}", namespace: "/event"), .connectError)
        XCTAssertEqual(SocketIOPacket.parse("42/event,[\"remoteValue\",{\"title\":\"x\"}]", namespace: "/event"), .event(name: "remoteValue", data: "{\"title\":\"x\"}"))
        XCTAssertEqual(SocketIOPacket.parse("42/other,[\"remoteValue\",{}]", namespace: "/event"), .other)
    }
}
