import Foundation
import Domain

struct CryptoCoinDTO: Decodable, Sendable {
    let id: String?
    let name: String
    let symbol: String
    let type: String
    let isActive: Bool
    let isNew: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case symbol
        case type
        case isActive = "is_active"
        case isNew = "is_new"
    }

    func toDomain() -> CryptoCoinEntity {
        CryptoCoinEntity(
            name: name,
            symbol: symbol,
            type: type,
            isActive: isActive,
            isNew: isNew,
            id: id
        )
    }
}
