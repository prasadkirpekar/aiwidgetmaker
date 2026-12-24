import Foundation
import SharedKit

// Error definitions & user-friendly error mapping (all AI prompts/parsers live on server in v2).
public enum AIServiceError: Error, LocalizedError, Equatable, Sendable {
    case proxyNotConfigured
    case signInRequired
    case insufficientCredits
    case byokKeyMissing(provider: String)
    case invalidKey(provider: String, status: Int)
    case generationFailed(String)
    case relayRejected(String)
    case httpStatus(Int, detail: String? = nil)
    case transport(String)

    public var message: String {
        switch self {
        case .proxyNotConfigured:
            return "Widget AI isn't available right now. Please try again shortly."
        case .signInRequired:
            return "Sign in with Apple to generate or edit widgets."
        case .insufficientCredits:
            return "You're out of Widget AI credits. Add more credits or switch to your own API key in Settings."
        case .byokKeyMissing(let p):
            return "No \(p) API key saved yet. Add one in Settings to continue."
        case .invalidKey(let p, _):
            return "Your \(p) API key wasn't accepted. Double-check the key and try again."
        case .generationFailed(let msg):
            return msg.isEmpty ? "Couldn't generate a clean widget for that request. Try rephrasing." : msg
        case .relayRejected(let msg):
            return msg
        case .httpStatus(let s, let detail):
            if let detail, !detail.isEmpty { return "Service error (\(s)): \(detail)" }
            return "Service error (\(s))."
        case .transport(let d):
            return "Connection issue: \(d)"
        }
    }

    public var errorDescription: String? { message }
}

public enum FriendlyError {
    public static func message(for error: Error) -> String {
        if let e = error as? ProviderRelayError {
            return e.errorDescription ?? "Couldn't reach your AI provider."
        }
        if let e = error as? AIServiceError {
            switch e {
            case .httpStatus(let code, _):
                switch code {
                case 429: return "Too many requests right now. Please wait a moment and try again."
                case 401, 403: return "Couldn't verify access. Please check your sign-in or API key in Settings."
                case 500...599: return "The AI service is temporarily unavailable. Please try again in a moment."
                default: return "Something went wrong talking to the AI service. Please try again."
                }
            case .transport:
                return "Couldn't connect right now. Check your internet connection and try again."
            default:
                return e.message
            }
        }
        if error is DecodingError {
            return "We received an unexpected response. Please try again."
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .cannotFindHost, .dnsLookupFailed, .cannotConnectToHost:
                return "Can't reach the server right now. Please try again."
            case .timedOut:
                return "Request timed out. Please try again."
            case .notConnectedToInternet:
                return "No internet connection."
            case .secureConnectionFailed:
                return "Couldn't establish a secure connection."
            case .networkConnectionLost:
                return "Connection interrupted. Please try again."
            default:
                return "Network issue. Please check your connection and try again."
            }
        }
        return "Something went wrong. Please try again."
    }
}
