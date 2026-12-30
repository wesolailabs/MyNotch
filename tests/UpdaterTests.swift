import AppKit
import Foundation
import CryptoKit

var failures = 0
func check(_ ok: Bool, _ what: String) { print(ok ? "  ok  \(what)" : "FAIL \(what)"); if !ok { failures += 1 } }

MainActor.assumeIsolated {
    let feed = """
    <?xml version="1.0" encoding="utf-8"?>
    <rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle" xmlns:mynotch="https://mynotch.app/ns/update">
      <channel><item><title>v1.2.3</title><sparkle:version>1.2.3</sparkle:version>
        <description>Bug fixes &amp; speed</description>
        <enclosure url="https://github.com/example/MyNotch/releases/latest/download/MyNotch.dmg" length="300" type="application/x-apple-diskimage" mynotch:signatureURL="https://github.com/example/MyNotch/releases/latest/download/MyNotch.dmg.sig" />
      </item></channel>
    </rss>
    """
    let parser = AppcastReader(data: Data(feed.utf8), repo: "example/MyNotch")
    check(parser.parse(), "appcast XML parses")
    check(parser.release?.version == "1.2.3", "version read from feed")
    check(parser.release?.notes == "Bug fixes & speed", "release notes decoded")
    check(parser.release?.dmg.scheme == "https" && parser.release?.sig.scheme == "https", "DMG and signature require HTTPS")
    let unsafe = feed.replacingOccurrences(of: "https://github.com/example/MyNotch/releases/latest/download/MyNotch.dmg", with: "http://example.invalid/MyNotch.dmg")
    let rejected = AppcastReader(data: Data(unsafe.utf8), repo: "example/MyNotch")
    check(rejected.parse() && rejected.release == nil, "HTTP enclosure is rejected")
    let privateKey = Curve25519.Signing.PrivateKey()
    let payload = Data("signed MyNotch release fixture".utf8)
    let file = FileManager.default.temporaryDirectory.appendingPathComponent("mynotch-update-\(UUID().uuidString).dmg")
    try! payload.write(to: file)
    let signature = Data(try! privateKey.signature(for: payload).base64EncodedString().utf8)
    let publicKey = privateKey.publicKey.rawRepresentation.base64EncodedString()
    check(Updater.verify(file: file, signature: signature, publicKey: publicKey), "Ed25519 release signature verifies")
    try! Data("tampered fixture".utf8).write(to: file)
    check(!Updater.verify(file: file, signature: signature, publicKey: publicKey), "tampered release is rejected")
    try? FileManager.default.removeItem(at: file)
}
exit(failures == 0 ? 0 : 1)
