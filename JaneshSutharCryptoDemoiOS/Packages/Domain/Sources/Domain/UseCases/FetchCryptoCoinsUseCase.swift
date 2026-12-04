//
//  FetchCryptoCoinsUseCase.swift
//  CryptoCoin
//
//  Created by Janesh Suthar
//

import Foundation

public protocol FetchCryptoCoinsUseCaseProtocol: Sendable {
    func execute() async throws -> [CryptoCoinEntity]
}

public actor FetchCryptoCoinsUseCase: FetchCryptoCoinsUseCaseProtocol {
    private let repository: CryptoRepositoryProtocol

    public init(repository: CryptoRepositoryProtocol) {
        self.repository = repository
    }

    /// Fetches crypto coins using the repository's network-first with cache-fallback policy.
    public func execute() async throws -> [CryptoCoinEntity] {
        try await repository.fetchCryptoCoins()
    }
}
