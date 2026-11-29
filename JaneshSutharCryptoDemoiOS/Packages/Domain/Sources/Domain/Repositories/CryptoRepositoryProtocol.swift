//
//  CryptoRepositoryProtocol.swift
//  CryptoCoin
//
//  Created by Janesh Suthar
//

import Foundation

public protocol CryptoRepositoryProtocol: Sendable {
    func fetchCryptoCoins() async throws -> [CryptoCoinEntity]
}
