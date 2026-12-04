//
//  CryptoNetworkDataSourceImpl.swift
//  CryptoCoin
//
//  Created by Janesh Suthar
//

import Foundation
import Domain
import Infrastructure

public actor CryptoNetworkDataSourceImpl: CryptoNetworkDataSource {
    private let networkClient: any NetworkClientProtocol

    public init(networkClient: any NetworkClientProtocol) {
        self.networkClient = networkClient
    }

    public func fetchCryptoCoins() async throws -> [CryptoCoinEntity] {
        let endpoint = Endpoint.createGETEndpoint(
            path: "/janeshsutharios/REST_GET_API/refs/heads/main/crypto-coins.json"
        )
        let response: [CryptoCoinDTO] = try await networkClient.request(endpoint: endpoint)
        return response.map { $0.toDomain() }
    }
}
