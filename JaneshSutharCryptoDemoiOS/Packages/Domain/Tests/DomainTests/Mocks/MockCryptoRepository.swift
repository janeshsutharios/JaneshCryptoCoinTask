import Domain

public final class MockCryptoRepository: CryptoRepositoryProtocol, @unchecked Sendable {
    public var coins: [CryptoCoinEntity] = []
    public var errorToThrow: (any Error)?

    public init() {}

    public func fetchCryptoCoins() async throws -> [CryptoCoinEntity] {
        if let errorToThrow { throw errorToThrow }
        return coins
    }
}
