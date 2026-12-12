import Foundation

/// Builds absolute, authenticated stream URLs for direct-play audio tracks.
public enum StreamURL {
    /// Resolve a play-session `contentUrl` (relative like `/api/items/:id/file/:ino`, or absolute)
    /// against `serverURL` and append the access token as a `token` query item.
    ///
    /// AVPlayer cannot send `Authorization` headers, so the token must travel in the URL.
    /// Verified against ABS 2.38.0: `/api/items/:id/file/:ino` returns 401 without a token and
    /// 206 `audio/mpeg` with `?token=<accessToken>`.
    public static func authenticated(serverURL: URL, contentUrl: String, accessToken: String?) -> URL {
        let base = URL(string: contentUrl, relativeTo: serverURL)?.absoluteURL ?? serverURL
        guard let accessToken, !accessToken.isEmpty,
              var components = URLComponents(url: base, resolvingAgainstBaseURL: false) else {
            return base
        }
        var items = components.queryItems ?? []
        items.append(URLQueryItem(name: "token", value: accessToken))
        components.queryItems = items
        return components.url ?? base
    }
}
