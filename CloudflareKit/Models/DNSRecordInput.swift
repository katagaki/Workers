import Foundation

public struct DNSRecordInput: Hashable, Sendable {
    public var type: String
    public var name: String
    public var content: String
    public var ttl: Int
    public var proxied: Bool?
    public var comment: String?
    public var priority: Int?

    public init(
        type: String,
        name: String,
        content: String,
        ttl: Int = 1,
        proxied: Bool? = nil,
        comment: String? = nil,
        priority: Int? = nil
    ) {
        self.type = type
        self.name = name
        self.content = content
        self.ttl = ttl
        self.proxied = proxied
        self.comment = comment
        self.priority = priority
    }

    public init(record: DNSRecord) {
        self.init(
            type: record.type,
            name: record.name,
            content: record.content,
            ttl: record.ttl,
            proxied: record.proxied,
            comment: record.comment,
            priority: record.priority
        )
    }

    public static let supportedTypes = ["A", "AAAA", "CNAME", "MX", "TXT", "NS", "SRV", "CAA", "PTR"]
    public static let proxiableTypes: Set<String> = ["A", "AAAA", "CNAME"]

    var acceptsPlainContent: Bool {
        Self.supportedTypes.contains(type) && type != "SRV" && type != "CAA"
    }

    public func canSave(replacing original: DNSRecord?) -> Bool {
        switch type {
        case "SRV", "CAA": structuredData != nil || original?.content == content
        default: true
        }
    }

    private var serviceFields: [String] {
        content.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    public var contentPriority: Int? {
        guard type == "SRV", serviceFields.count == 4 else { return nil }
        return UInt16(serviceFields[0]).map(Int.init)
    }

    // Cloudflare rejects SRV and CAA records that only carry a content string.
    var structuredData: JSONValue? {
        switch type {
        case "SRV":
            var fields = serviceFields
            let hasContentPriority = fields.count == 4
            if hasContentPriority { fields.removeFirst() }
            guard fields.count == 3, let priority = hasContentPriority ? contentPriority : priority,
                  let weight = Int(fields[0]), let port = Int(fields[1]) else { return nil }
            return .object([
                "priority": .number(Double(priority)),
                "weight": .number(Double(weight)),
                "port": .number(Double(port)),
                "target": .string(fields[2])
            ])
        case "CAA":
            let fields = content.split(maxSplits: 2, whereSeparator: \.isWhitespace).map(String.init)
            guard fields.count == 3, let flags = Int(fields[0]) else { return nil }
            let value = fields[2].trimmingCharacters(in: CharacterSet(charactersIn: "\" "))
            guard !value.isEmpty else { return nil }
            return .object(["flags": .number(Double(flags)), "tag": .string(fields[1]), "value": .string(value)])
        default:
            return nil
        }
    }
}
