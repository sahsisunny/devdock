import Foundation

public struct RedactionResult: Sendable, Equatable {
    public let text: String
    public let redacted: Bool

    public init(text: String, redacted: Bool) {
        self.text = text
        self.redacted = redacted
    }
}

public enum Redactor {
    public static let placeholder = "[REDACTED]"

    private struct Rule: Sendable {
        let name: String
        let regex: NSRegularExpression
        let replacement: String
    }

    // Compiled once, immutable, safe for concurrent reads across tasks.
    private static let rules: [Rule] = {
        let specs: [(String, String, NSRegularExpression.Options, String)] = [
            // Private key blocks (multiline, dot matches newline)
            (
                "private_key_block",
                #"-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----[\s\S]*?-----END [A-Z0-9 ]*PRIVATE KEY-----"#,
                [],
                placeholder
            ),
            // GitHub fine-grained & classic tokens
            (
                "github_pat",
                #"\bgithub_pat_[A-Za-z0-9_]{20,}\b"#,
                [],
                placeholder
            ),
            (
                "github_token",
                #"\bgh[pousr]_[A-Za-z0-9]{20,}\b"#,
                [],
                placeholder
            ),
            // GitLab personal access tokens
            (
                "gitlab_pat",
                #"\bglpat-[A-Za-z0-9_\-]{16,}\b"#,
                [],
                placeholder
            ),
            // AWS access key IDs (AKIA / ASIA / ABIA / ACCA)
            (
                "aws_access_key",
                #"\b(?:AKIA|ASIA|ABIA|ACCA)[0-9A-Z]{16}\b"#,
                [],
                placeholder
            ),
            // Slack tokens (xoxb-, xoxp-, xoxa-, xoxr-, xoxs-, xoxe.xoxp-, xapp-)
            (
                "slack_token",
                #"\bxox[baprs]-[A-Za-z0-9\-]{10,}\b|\bxapp-[0-9]-[A-Za-z0-9\-]{10,}\b"#,
                [],
                placeholder
            ),
            // Anthropic / OpenAI-style sk- keys (including sk-proj-, sk-ant-, sk-...)
            (
                "sk_api_key",
                #"\bsk-(?:(?:proj|ant|live|test|svcacct)-)?[A-Za-z0-9_\-]{20,}\b"#,
                [],
                placeholder
            ),
            // JWT-like three-segment base64url strings starting with eyJ
            (
                "jwt",
                #"\beyJ[A-Za-z0-9_\-]{8,}\.eyJ[A-Za-z0-9_\-]{8,}\.[A-Za-z0-9_\-]{8,}\b"#,
                [],
                placeholder
            ),
            // Bearer <token>
            (
                "bearer_token",
                #"(?i)\bBearer\s+[A-Za-z0-9\-._~+/=]{12,}"#,
                [],
                "Bearer \(placeholder)"
            ),
            // URLs with embedded user:pass@host (http/https/ssh/git)
            (
                "url_userinfo",
                #"\b((?:https?|ssh|git)://)[^\s/@:]+:[^\s/@]+@"#,
                [.caseInsensitive],
                "$1\(placeholder)@"
            )
        ]

        return specs.compactMap { name, pattern, options, replacement in
            guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else {
                return nil
            }
            return Rule(name: name, regex: regex, replacement: replacement)
        }
    }()

    public static func redact(_ input: String) -> RedactionResult {
        guard !input.isEmpty else {
            return RedactionResult(text: input, redacted: false)
        }
        var current = input
        var didRedact = false

        for rule in rules {
            let range = NSRange(current.startIndex..<current.endIndex, in: current)
            guard rule.regex.firstMatch(in: current, options: [], range: range) != nil else {
                continue
            }
            let updated = rule.regex.stringByReplacingMatches(
                in: current,
                options: [],
                range: range,
                withTemplate: rule.replacement
            )
            if updated != current {
                didRedact = true
                current = updated
            }
        }

        return RedactionResult(text: current, redacted: didRedact)
    }

    public static func redactOptional(_ input: String?) -> (text: String?, redacted: Bool) {
        guard let input else { return (nil, false) }
        let res = redact(input)
        return (res.text, res.redacted)
    }

    /// Strips embedded credentials from a remote URL (both `scheme://user:pass@host` and `scheme://token@host`).
    public static func stripURLCredentials(_ rawURL: String) -> RedactionResult {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return RedactionResult(text: trimmed, redacted: false)
        }

        var result = trimmed
        var redacted = false

        // Strip scheme://user:pass@host or scheme://token@host (excluding scp-like git@github.com:org/repo.git)
        if let regex = try? NSRegularExpression(
            pattern: #"^([A-Za-z][A-Za-z0-9+.\-]*://)([^/\s@]+)@"#,
            options: []
        ) {
            let range = NSRange(result.startIndex..<result.endIndex, in: result)
            if regex.firstMatch(in: result, options: [], range: range) != nil {
                result = regex.stringByReplacingMatches(
                    in: result,
                    options: [],
                    range: range,
                    withTemplate: "$1"
                )
                redacted = true
            }
        }

        let tokenPass = redact(result)
        return RedactionResult(text: tokenPass.text, redacted: redacted || tokenPass.redacted)
    }
}
