import Foundation

enum AppConfig {
    static let homeURL = URL(string: "https://net11.cc/home")!
    static let playerOrigin = "https://net89.cc"
    static let playerReferer = "https://net89.cc/"
    static let acceptLanguage = "hi,en;q=0.9"
    static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Mobile/15E148 Safari/604.1"

    static let allowedHosts: [String] = [
        "net11.cc",
        "net89.cc",
        "imgcdn.kim",
        "freecdn4.top",
        "jwpcdn.com",
        "jwpltx.com",
        "jwplayer.com",
    ]

    static let blockedHosts: Set<String> = [
        "whos.amung.us", "histats.com", "i0.wp.com", "statcounter.com",
        "c.statcounter.com", "hotjar.com", "clarity.ms",
        "monetag.com", "publishers.monetag.com", "propellerads.com",
        "adsterra.com", "popads.net", "popcash.net", "oadz.com",
        "adservice.google.com", "googleadservices.com",
        "googlesyndication.com", "doubleclick.net", "adnxs.com", "pubmatic.com",
        "rubiconproject.com", "criteo.com", "outbrain.com", "taboola.com",
        "amazon-adsystem.com", "cdn.ampproject.org",
        "refpa.com", "refpa.top", "referair.com", "refpa32010.com",
        "go.bestgames.com", "bestgames.com", "slots.guru",
        "mobidetects.store",
    ]

    static let blockedPatterns: [NSRegularExpression] = [
        try! NSRegularExpression(pattern: #"^refpa\d+\.(com|top|xyz|org|net)$"#, options: [.caseInsensitive]),
        try! NSRegularExpression(pattern: #"(^|\.)refpa[a-z0-9]*\.(com|top|xyz)$"#, options: [.caseInsensitive]),
        try! NSRegularExpression(pattern: #"^(go|click|track|trk|redirect|rd)\.bestgames\.com$"#, options: [.caseInsensitive]),
    ]

    static func isAllowedHost(_ host: String) -> Bool {
        let lower = host.lowercased()
        return allowedHosts.contains { lower == $0 || lower.hasSuffix("." + $0) }
    }

    static func isBlockedURL(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased(), !host.isEmpty else { return false }
        if isAllowedHost(host) { return false }

        var candidate = host
        while !candidate.isEmpty {
            if blockedHosts.contains(candidate) { return true }
            guard let dot = candidate.firstIndex(of: ".") else { break }
            candidate = String(candidate[candidate.index(after: dot)...])
        }

        let range = NSRange(host.startIndex..., in: host)
        return blockedPatterns.contains { $0.firstMatch(in: host, range: range) != nil }
    }
}
