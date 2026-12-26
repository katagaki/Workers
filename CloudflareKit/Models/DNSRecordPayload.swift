import Foundation

struct DNSRecordPayload: Encodable {
    let type: String
    let name: String
    let content: String?
    let data: JSONValue?
    let ttl: Int
    let proxied: Bool?
    let comment: String?
    let priority: Int?

    init(_ input: DNSRecordInput, replacing original: DNSRecord? = nil) {
        type = input.type
        name = input.name
        data = input.structuredData
        let keepsContent = original?.content == input.content && !input.acceptsPlainContent
        content = data != nil || keepsContent ? nil : input.content
        ttl = input.ttl
        proxied = input.proxied
        // PATCH leaves out nil fields, so removing a comment needs an explicit empty one.
        comment = input.comment ?? (original?.comment == nil ? nil : "")
        priority = input.contentPriority ?? input.priority
    }
}
