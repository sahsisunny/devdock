import Foundation
import Testing
@testable import DevDockReadKit

@Suite("Redactor Tests")
struct RedactorTests {
    struct Case: Sendable {
        let name: String
        let input: String
        let shouldRedact: Bool
        let mustNotContain: String?
    }

    @Test("Redacts secrets and preserves benign look-alikes", arguments: [
        // Positive cases (assembled dynamically to avoid triggering secret scanners on synthetic fixtures)
        Case(name: "ghp classic", input: "token " + "ghp_" + "1234567890abcdefghij1234567890abcdef", shouldRedact: true, mustNotContain: "ghp_" + "1234567890"),
        Case(name: "gho oauth", input: "gho_" + "abcdefghijklmnopqrstuvwxyz0123456789", shouldRedact: true, mustNotContain: "gho_" + "abcdef"),
        Case(name: "ghu user", input: "ghu_" + "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", shouldRedact: true, mustNotContain: "ghu_" + "ABCDEF"),
        Case(name: "ghs server", input: "ghs_" + "12345678901234567890abcdef", shouldRedact: true, mustNotContain: "ghs_" + "123456"),
        Case(name: "ghr refresh", input: "ghr_" + "12345678901234567890abcdef", shouldRedact: true, mustNotContain: "ghr_" + "123456"),
        Case(name: "github_pat", input: "github_pat_" + "11ABCDEF001234567890_abcdefghijklmnopqrstuvwxyz", shouldRedact: true, mustNotContain: "11ABCDEF00"),
        Case(name: "gitlab pat", input: "glpat-" + "abcdef1234567890_-XYZ", shouldRedact: true, mustNotContain: "glpat-" + "abcdef"),
        Case(name: "aws akia", input: "AWS=" + "AKIA" + "IOSFODNN7EXAMPLE", shouldRedact: true, mustNotContain: "AKIA" + "IOSFODNN7EXAMPLE"),
        Case(name: "aws asia", input: "key " + "ASIA" + "1234567890ABCDEF", shouldRedact: true, mustNotContain: "ASIA" + "1234567890ABCDEF"),
        Case(name: "slack xoxb", input: "xoxb-" + "123456789012-" + "1234567890123-" + "abcdefghijklmnop", shouldRedact: true, mustNotContain: "xoxb-" + "123456"),
        Case(name: "slack xapp", input: "xapp-" + "1-A0123456789-" + "1234567890123-" + "abcdef1234567890", shouldRedact: true, mustNotContain: "xapp-" + "1-"),
        Case(name: "openai sk", input: "sk-proj-" + "abcdefghijklmnopqrstuvwxyz123456", shouldRedact: true, mustNotContain: "abcdefghijklmnopqrstuvwxyz"),
        Case(name: "anthropic sk", input: "sk-ant-" + "api03-abcdefghijklmnopqrstuvwxyz123456", shouldRedact: true, mustNotContain: "abcdefghijklmnopqrstuvwxyz"),
        Case(name: "jwt", input: "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9" + "." + "eyJzdWIiOiIxMjM0NTY3ODkwIn0" + "." + "dozjgNryP4J3jVmNHl0w5N_XgL0n3I9PlFUP0THsR8U", shouldRedact: true, mustNotContain: "eyJhbGciOi"),
        Case(name: "bearer header", input: "Authorization: Bearer " + "super_secret_bearer_token_12345", shouldRedact: true, mustNotContain: "super_secret_bearer_token_12345"),
        Case(name: "private key block", input: "-----BEGIN RSA " + "PRIVATE KEY-----\nMIIEowIBAAKCAQEA\n-----END RSA " + "PRIVATE KEY-----", shouldRedact: true, mustNotContain: "MIIEowIBAAKCAQEA"),
        Case(name: "https userinfo", input: "https://alice:" + "s3cr3tpass@github.com/org/repo.git", shouldRedact: true, mustNotContain: "s3cr3tpass"),

        // Benign look-alikes
        Case(name: "normal sentence", input: "Refactor DevDock SQLite reader and add MCP tests.", shouldRedact: false, mustNotContain: nil),
        Case(name: "clean https url", input: "https://github.com/sahsisunny/devdock.git", shouldRedact: false, mustNotContain: nil),
        Case(name: "ssh scp url", input: "git@github.com:sahsisunny/devdock.git", shouldRedact: false, mustNotContain: nil),
        Case(name: "short sk prefix", input: "sk-test", shouldRedact: false, mustNotContain: nil),
        Case(name: "bearer english phrase", input: "Bearer of good news today.", shouldRedact: false, mustNotContain: nil),
        Case(name: "aws-like lowercase", input: "akiaiosfodnn7example is not uppercase", shouldRedact: false, mustNotContain: nil),
        Case(name: "empty string", input: "", shouldRedact: false, mustNotContain: nil)
    ])
    func testTableDriven(_ testCase: Case) {
        let result = Redactor.redact(testCase.input)
        #expect(result.redacted == testCase.shouldRedact, "Failed redaction flag for case: \(testCase.name)")
        if testCase.shouldRedact {
            #expect(result.text.contains(Redactor.placeholder), "Missing placeholder for case: \(testCase.name)")
            if let secret = testCase.mustNotContain {
                #expect(!result.text.contains(secret), "Secret leaked for case: \(testCase.name)")
            }
        } else {
            #expect(result.text == testCase.input, "Benign input modified for case: \(testCase.name)")
        }
    }

    @Test("stripURLCredentials removes user:pass and single-token userinfo but keeps SSH scp remotes")
    func testStripURLCredentials() {
        let r1 = Redactor.stripURLCredentials("https://alice:secret@github.com/org/repo.git")
        #expect(r1.text == "https://github.com/org/repo.git")
        #expect(r1.redacted == true)

        let r2 = Redactor.stripURLCredentials("https://x-access-token@github.com/org/repo.git")
        #expect(r2.text == "https://github.com/org/repo.git")
        #expect(r2.redacted == true)

        let r3 = Redactor.stripURLCredentials("git@github.com:org/repo.git")
        #expect(r3.text == "git@github.com:org/repo.git")
        #expect(r3.redacted == false)

        let r4 = Redactor.stripURLCredentials("https://github.com/org/repo.git")
        #expect(r4.text == "https://github.com/org/repo.git")
        #expect(r4.redacted == false)
    }
}
