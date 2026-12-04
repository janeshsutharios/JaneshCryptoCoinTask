# Clean Architecture Audit & Remediation Plan

## Goal Description

Audit and refine the `CryptoCoinTask` iOS repository against Robert C. Martin's (Uncle Bob's) Clean Architecture principles (**The Dependency Rule**, concentric layers, and **Component Principles**) and Apple's local Swift Package & Core Data guidance—without introducing unnecessary abstractions for screen-level presentation logic.

### Current Architecture vs. Target Clean Architecture

```mermaid
flowchart LR
    subgraph Current["Current Dependencies & Coupling"]
        direction TB
        C_App["App (AppDIContainer)"] --> C_Pres["Presentation"]
        C_App --> C_Data["Data"]
        C_App --> C_Infra["Infrastructure (has Crypto Endpoint + Entity Decoding)"]
        C_App --> C_Dom["Domain (has Decodable + CodingKeys + Cache/Network Methods)"]
        C_Pres --> C_Dom
        C_Pres --> C_Com["Common (has UI Constants + unused Reachability)"]
        C_Data --> C_Dom
        C_Data --> C_Infra
        C_Data --> C_Com
        C_Infra --> C_Dom
        C_Infra --> C_Com
    end

    subgraph Target["Target Clean Architecture Dependencies"]
        direction TB
        T_App["App (Composition Root)"] --> T_Pres["Presentation (UI + ViewModels + UI Constants)"]
        T_App --> T_Data["Data (Repositories + DTOs + Endpoints + CoreData)"]
        T_App --> T_Infra["Infrastructure (Generic Networking)"]
        T_App --> T_Dom["Domain (Pure Entities + UseCases + Repo Protocols)"]
        T_Pres --> T_Dom
        T_Pres --> T_Com["Common (Platform-Agnostic Utils)"]
        T_Data --> T_Dom
        T_Data --> T_Infra
        T_Data --> T_Com
        T_Infra --> T_Com
    end
```

---

## Audit Findings: What Works Well vs. Issues Found

### What Already Adheres Well
- **Modularized Swift Packages** (`Domain`, `Data`, `Infrastructure`, `Presentation`, `Common`) enforce compile-time dependency boundaries.
- **`Presentation` is decoupled from `Data` and `Infrastructure`**: `Presentation/Package.swift` depends only on `Common` and `Domain`.
- **Composition Root**: `AppDIContainer.swift` composes concrete implementations outside feature modules.
- **Testable Networking & CoreData Isolation**: `NetworkManager` accepts an injectable `NetworkSessionProtocol`, and `CryptoCoinCoreData` managed objects stay inside `Data`.

### Issues & Improvement Areas (Prioritized)

1. **Feature Coupling in `Infrastructure` (Layer Responsibility Issue)**
   - In Clean Architecture, outer layers *may* depend on inner layers, so `Infrastructure → Domain` is not inherently a Dependency Rule violation. The practical problem is that `Infrastructure/Package.swift`, `APIServiceProtocol.swift`, and `NetworkServiceManager.swift` embed a crypto-specific endpoint path and `[CryptoCoinEntity]` decoding inside `Infrastructure`.
   - Moving feature-specific endpoints, DTOs, and decoding into `Data` makes `Infrastructure` generic and eliminates feature coupling.

2. **`Domain` Entity Coupled to External JSON Format (`CryptoCoinEntity.swift`)**
   - `CryptoCoinEntity.swift` (line 10) conforms to `Decodable` and defines JSON `CodingKeys` (`is_active`, `is_new`).
   - Business entities should not be tied to the API's wire format; decode a `CryptoCoinDTO` in `Data` and map it to a plain `CryptoCoinEntity`.

3. **Persistence & Transport Mechanisms Leaking into `Domain` (`CryptoRepositoryProtocol.swift`, `FetchCryptoCoinsUseCase.swift`)**
   - `CryptoRepositoryProtocol.swift` (line 10) exposes `getCryptoCoinsFromNetwork()`, `getCryptoCoinsFromCache()`, and `saveCryptoCoinsIntoCache(_:)`, and `FetchCryptoCoinsUseCase.swift` (line 28) exposes `execute(fromNetwork: Bool)`.
   - Narrowing the contract to `fetchCryptoCoins()` keeps source-selection and caching policy inside `Data`.

4. **Core Data Store Initialization & Error Reporting (`CoreDataHelper.swift`, `CryptoLocalDataSourceImpl.swift`, `LocalStorageError.swift`)**
   - `CoreDataHelper.swift` (line 31) captures `loadPersistentStores` completion error in a local variable and reads it immediately after the call returns instead of awaiting the completion handler—Apple documents that the stack is ready only once that callback fires.
   - `CryptoLocalDataSourceImpl.swift` (line 26) maps every `context.fetch` failure to `LocalStorageError.objectNotFound`, conflating a database failure with a missing object (while an empty store returns `[]`).
   - `LocalStorageError` does not conform to `LocalizedError`.

5. **Cache-Fallback & Dual-Failure Behavior**
   - `CryptoRepository.swift` (lines 22–31) silently returns cached data on network failure and rethrows the network error if cache is empty or fails (`try?`). This behavior needs explicit tests and a deliberate UI decision on whether to notify the user when showing cached/offline data.

6. **Proportional Cleanup (`Common` & `Presentation`)**
   - `Constants.swift` (line 10) puts UI-only `FilterOption`, `LayoutConstants` (`samllFontSize` typo), and `Spacing` in `Common`.
   - `Reachability.swift` has zero callers outside `Reachability.swift` and `CommonTests.swift`.
   - Search/filter logic in `CryptoListViewModel` is screen-level presentation logic and can remain in `Presentation` (extracting a pure filter helper or `CryptoCoinDisplayItem` only if complexity or reuse grows).

---

## User Review Required

> [!IMPORTANT]
> **UI Decision on Cache Fallback**: When the network request fails and `CryptoRepository` returns cached coins, should the UI display cached data silently (current behavior) or show a non-blocking offline/stale-data indicator?

---

## Proposed Changes (Execution Order)

### Phase 1: Move API DTOs & Endpoint Construction into `Data`; Make `Infrastructure` Generic

#### [MODIFY] `JaneshSutharCryptoDemoiOS/Packages/Infrastructure/Package.swift`
- Remove `"Domain"` from `Infrastructure` dependencies once `APIServiceProtocol` and `NetworkServiceManager` are removed.

#### [MODIFY] `JaneshSutharCryptoDemoiOS/Packages/Infrastructure/Sources/Infrastructure/Network/NetworkManager.swift`
- Extract `public protocol NetworkClientProtocol: Sendable` with `func request<T: Decodable>(endpoint: Endpoint) async throws -> T`, and conform `NetworkManager` to it.

#### [DELETE] `JaneshSutharCryptoDemoiOS/Packages/Infrastructure/Sources/Infrastructure/Network/Protocols/APIServiceProtocol.swift`
#### [DELETE] `JaneshSutharCryptoDemoiOS/Packages/Infrastructure/Sources/Infrastructure/Network/NetworkServiceManager.swift`
- Remove crypto-specific endpoint and entity decoding from `Infrastructure`.

#### [NEW] `JaneshSutharCryptoDemoiOS/Packages/Data/Sources/Data/DataSources/Network/DTOs/CryptoCoinDTO.swift`
- Define `CryptoCoinDTO: Decodable, Sendable` with snake_case `CodingKeys` (`is_active`, `is_new`) and `func toDomain() -> CryptoCoinEntity`.

#### [MODIFY] `JaneshSutharCryptoDemoiOS/Packages/Data/Sources/Data/DataSources/Network/CryptoNetworkDataSourceImpl.swift`
- Depend on `any NetworkClientProtocol`, construct the crypto `Endpoint`, decode `[CryptoCoinDTO]`, and map to `[CryptoCoinEntity]`.

---

### Phase 2: Clean `Domain` Entity & Narrow Repository / Use-Case Contract

#### [MODIFY] `JaneshSutharCryptoDemoiOS/Packages/Domain/Sources/Domain/Entities/CryptoCoinEntity.swift`
- Remove `Decodable` conformance and `CodingKeys`; conform to `Equatable, Hashable, Sendable`.

#### [MODIFY] `JaneshSutharCryptoDemoiOS/Packages/Domain/Sources/Domain/Repositories/CryptoRepositoryProtocol.swift`
- Narrow to:
```swift
public protocol CryptoRepositoryProtocol: Sendable {
    func fetchCryptoCoins() async throws -> [CryptoCoinEntity]
}
```

#### [MODIFY] `JaneshSutharCryptoDemoiOS/Packages/Domain/Sources/Domain/UseCases/FetchCryptoCoinsUseCase.swift`
- Remove `execute(fromNetwork: Bool)` so `FetchCryptoCoinsUseCaseProtocol` exposes only `func execute() async throws -> [CryptoCoinEntity]`.

#### [MODIFY] `JaneshSutharCryptoDemoiOS/Packages/Data/Sources/Data/Repositories/CryptoRepository.swift`
- Make `getCryptoCoinsFromNetwork()`, `getCryptoCoinsFromCache()`, and `saveCryptoCoinsIntoCache(_:)` `private` implementation details.

---

### Phase 3: Fix Core Data Initialization, Error Reporting & Cache-Fallback Tests

#### [MODIFY] `JaneshSutharCryptoDemoiOS/Packages/Data/Sources/Data/DataSources/Local/CoreDataHelper.swift`
- Remove unused `import Domain`.
- Await `loadPersistentStores` completion handler (via `async init` with `withCheckedThrowingContinuation`) so the persistent stack is guaranteed ready before `CoreDataHelper` is returned.

#### [MODIFY] `JaneshSutharCryptoDemoiOS/Packages/Data/Sources/Data/DataSources/Local/LocalStorageError.swift`
- Add `case fetchFailed(any Error)` and conform `LocalStorageError` to `LocalizedError` (`var errorDescription: String?`).

#### [MODIFY] `JaneshSutharCryptoDemoiOS/Packages/Data/Sources/Data/DataSources/Local/CryptoLocalDataSourceImpl.swift`
- Throw `LocalStorageError.fetchFailed(error)` when `context.fetch` fails, keeping empty store (`[]`) distinct from database errors.

#### [MODIFY] `JaneshSutharCryptoDemoiOS/Application/AppDIContainer.swift` & `JaneshSutharCryptoDemoiOS/Application/SceneDelegate.swift`
- Wire `NetworkManager` directly into `CryptoNetworkDataSourceImpl` (removing `NetworkServiceManager`), and await `try await CoreDataHelper()` if `CoreDataHelper.init` becomes `async`.

---

### Phase 4: Proportional Cleanup (`Common` & Optional `Presentation` Refinements)

#### [MODIFY] `JaneshSutharCryptoDemoiOS/Packages/Common/Sources/Utils/Constants.swift`
- Move `FilterOption`, `LayoutConstants` (fixing `samllFontSize` -> `smallFontSize`), and `Spacing` into `Presentation`.

#### [DELETE] `JaneshSutharCryptoDemoiOS/Packages/Common/Sources/Utils/Reachability.swift`
- Remove unused `Reachability` (confirmed zero callers outside `Reachability.swift` and `CommonTests.swift`).

#### Presentation Scope (Keep Simple)
- Keep search & filter logic in `CryptoListViewModel` (`Presentation`).
- Optional: extract a pure filter helper or `CryptoCoinDisplayItem` only if formatting/filtering complexity grows.

---

### Phase 5: Unit Tests Across Packages

- **`DomainTests`**: Update `GetCryptoCoinsUseCaseTests` and `MockCryptoRepository` for the narrowed `fetchCryptoCoins()` contract.
- **`InfrastructureTests`**: Test `NetworkManager` with a generic `Decodable` test struct (removing `import Domain`).
- **`DataTests`**: Add `CryptoCoinDTO.toDomain()` mapping tests, `LocalStorageError.fetchFailed` distinction tests, and explicit tests for:
  1. Network failure + non-empty cache -> returns cached coins.
  2. Network failure + empty cache -> throws network error.
  3. Network failure + cache `fetchFailed` error -> throws expected error cleanly.
- **`CommonTests`**: Remove `Reachability` test if `Reachability.swift` is deleted.

---

## Verification Plan

### Automated Tests
Run the full Xcode test suite across all local Swift Packages and the main app test target:
```bash
xcodebuild test \
  -project JaneshSutharCryptoDemoiOS.xcodeproj \
  -scheme JaneshSutharCryptoDemoiOS \
  -destination 'platform=iOS Simulator,name=iPhone 16'
```
*(Exact simulator name will be verified via `xcrun simctl list devices` before running.)*

### Boundary Verification
- Verify `Infrastructure` has no feature-specific endpoints or entity decoding.
- Verify `Domain` has no `Decodable`/`CodingKeys` or source-specific (`fromNetwork` / `Cache`) contracts.
- Verify `CoreDataHelper` awaits `loadPersistentStores` completion before exposing the container.
