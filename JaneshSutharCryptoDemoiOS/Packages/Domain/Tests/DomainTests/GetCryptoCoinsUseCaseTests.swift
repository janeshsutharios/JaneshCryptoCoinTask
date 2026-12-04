import XCTest
@testable import Domain

final class GetCryptoCoinsUseCaseTests: XCTestCase {
    func testExecute_returnsRepositoryCoins() async throws {
        let repository = MockCryptoRepository()
        let expected = [CryptoCoinEntity(name: "Bitcoin", symbol: "BTC", type: "coin", isActive: true, isNew: true, id: "btc")]
        repository.coins = expected
        let useCase = FetchCryptoCoinsUseCase(repository: repository)

        let result = try await useCase.execute()

        XCTAssertEqual(result, expected)
    }

    func testExecute_propagatesRepositoryError() async {
        let repository = MockCryptoRepository()
        let expectedError = NSError(domain: "Repository", code: 1)
        repository.errorToThrow = expectedError
        let useCase = FetchCryptoCoinsUseCase(repository: repository)

        do {
            _ = try await useCase.execute()
            XCTFail("Expected repository error")
        } catch {
            XCTAssertEqual((error as NSError).domain, expectedError.domain)
            XCTAssertEqual((error as NSError).code, expectedError.code)
        }
    }
}
