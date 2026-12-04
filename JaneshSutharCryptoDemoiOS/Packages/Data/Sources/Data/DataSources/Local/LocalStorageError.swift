//
//  LocalStorageError.swift
//  CryptoCoin
//
//  Created by Janesh Suthar
//

import Foundation

public enum LocalStorageError: Error, LocalizedError {
    case objectNotFound
    case fetchFailed(any Error)
    case failedToSave
    case invalidData

    public var errorDescription: String? {
        switch self {
        case .objectNotFound:
            return "The requested object was not found in the local storage."
        case .fetchFailed(let error):
            return "Failed to fetch data from local storage: \(error.localizedDescription)"
        case .failedToSave:
            return "Failed to save the data to local storage."
        case .invalidData:
            return "The data provided is invalid for storage."
        }
    }
}
