import Foundation

/// The address that opens the phone's mail app on an email already begun.
public enum MailLink {
    public static func url(to address: String, subject: String, body: [String]) -> URL {
        var parts = URLComponents()
        parts.scheme = "mailto"
        parts.path = address
        // RFC 6068: a line ends in both characters.
        parts.queryItems = [URLQueryItem(name: "subject", value: subject),
                            URLQueryItem(name: "body", value: body.joined(separator: "\r\n"))]
        // Left bare, a «+» in a name is read as a space by some.
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return parts.url!
    }
}
