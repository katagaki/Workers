import Foundation

struct ResultInfo: Decodable {
    let totalPages: Int?
    let cursor: String?
    let isTruncated: Bool?
    let delimited: [String]?
}
