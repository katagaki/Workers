import Foundation

struct ZoneUniqueVisitorsData: Decodable {
    struct Group: Decodable {
        struct Unique: Decodable {
            let uniques: Int
        }

        let uniq: Unique
    }

    let httpRequests1hGroups: [Group]?
    let httpRequests1dGroups: [Group]?
}
