import Foundation

public struct EngineIOOpen: Equatable, Sendable {
    public let sid: String
    public let pingInterval: Int
    public let pingTimeout: Int
}

public enum EngineIOPacket: Equatable, Sendable {
    case open(EngineIOOpen), close, ping, pong, message(String), noop, unknown(String)

    /// ADR 0032 rule 5: decodes packets separated by the polling record separator.
    public static func decodePayload(_ text: String) -> [EngineIOPacket] {
        text.split(separator: "\u{001e}", omittingEmptySubsequences: true).map { packet in
            let value = String(packet)
            guard let kind = value.first else { return .unknown(value) }
            let payload = String(value.dropFirst())
            switch kind {
            case "0":
                guard let data = payload.data(using: .utf8),
                      let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let sid = object["sid"] as? String,
                      let interval = object["pingInterval"] as? Int,
                      let timeout = object["pingTimeout"] as? Int else { return .unknown(value) }
                return .open(EngineIOOpen(sid: sid, pingInterval: interval, pingTimeout: timeout))
            case "1": return .close
            case "2": return .ping
            case "3": return .pong
            case "4": return .message(payload)
            case "6": return .noop
            default: return .unknown(value)
            }
        }
    }
}

public enum SocketIOPacket: Equatable, Sendable {
    case connected, disconnected, connectError
    case event(name: String, data: String)
    case other

    /// ADR 0032 rule 5: parses one Engine.IO message for the requested namespace.
    public static func parse(_ message: String, namespace: String) -> SocketIOPacket {
        guard message.first == "4" else { return .other }
        let packet = String(message.dropFirst())
        guard let type = packet.first else { return .other }
        let body = String(packet.dropFirst())
        let namespaceText: String
        if body.hasPrefix("/") {
            namespaceText = String(body.prefix { $0 != "," })
            guard namespaceText == namespace else { return .other }
        } else {
            namespaceText = "/"
            guard namespaceText == namespace else { return .other }
        }
        let content = body.hasPrefix("/") ? String(body.dropFirst(namespaceText.count + (body.contains(",") ? 1 : 0))) : body
        switch type {
        case "0": return .connected
        case "1": return .disconnected
        case "4": return .connectError
        case "2":
            guard let data = content.data(using: .utf8),
                  let array = try? JSONSerialization.jsonObject(with: data) as? [Any],
                  let name = array.first as? String else { return .other }
            let eventData: String
            if array.count > 1, let encoded = try? JSONSerialization.data(withJSONObject: array[1], options: [.fragmentsAllowed]) {
                eventData = String(decoding: encoded, as: UTF8.self)
            } else {
                eventData = "{}"
            }
            return .event(name: name, data: eventData)
        default: return .other
        }
    }
}
