import Foundation

/// Errors thrown by the Audiobookshelf client and related components.
public enum ABSError: Error, LocalizedError, Equatable {
    case invalidURL
    case networkError(underlying: String)
    case httpError(statusCode: Int, message: String?)
    case decodingError(underlying: String)
    case authenticationFailed
    case notAuthenticated
    case serverError(message: String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid server URL."
        case .networkError(let underlying):
            return "Network error: \(underlying)"
        case .httpError(let statusCode, let message):
            if let message, !message.isEmpty {
                return "Server error (HTTP \(statusCode)): \(message)"
            }
            return "Server error (HTTP \(statusCode))."
        case .decodingError(let underlying):
            return "Failed to decode server response: \(underlying)"
        case .authenticationFailed:
            return "Authentication failed. Check your credentials."
        case .notAuthenticated:
            return "Not authenticated. Please log in."
        case .serverError(let message):
            return message
        }
    }

    /// Helper to wrap a DecodingError with its full debug context.
    public static func decoding(_ error: Error) -> ABSError {
        let ns = error as NSError
        let detail = ns.userInfo.isEmpty ? String(describing: error) : ns.userInfo.description
        return .decodingError(underlying: detail)
    }
}
