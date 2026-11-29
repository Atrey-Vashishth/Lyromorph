import Security
import XCTest
@testable import LyromorphLyrics

final class KeychainSecretsStoreTests: XCTestCase {
    private let key = SecretKey.llmAPIKey

    func testReadsCurrentSecret() throws {
        let fixture = makeStore()
        defer { cleanup(service: fixture.service) }
        try seed("stored-value", service: fixture.service)

        XCTAssertEqual(fixture.store.string(for: key), "stored-value")
    }

    func testSetUpdatesExistingSecret() throws {
        let fixture = makeStore()
        defer { cleanup(service: fixture.service) }
        try seed("old-value", service: fixture.service)

        XCTAssertTrue(fixture.store.set("current-value", for: key))
        XCTAssertEqual(readDirect(service: fixture.service).value, "current-value")
    }

    func testSetWritesCurrentService() throws {
        let fixture = makeStore()
        defer { cleanup(service: fixture.service) }

        XCTAssertTrue(fixture.store.set("current-value", for: key))
        XCTAssertEqual(readDirect(service: fixture.service).value, "current-value")
    }

    func testRemoveDeletesCurrentSecret() throws {
        let fixture = makeStore()
        defer { cleanup(service: fixture.service) }
        try seed("current-value", service: fixture.service)

        XCTAssertTrue(fixture.store.remove(key))
        XCTAssertEqual(readDirect(service: fixture.service).status, errSecItemNotFound)
    }

    func testReadsLegacySecretWhenCurrentServiceIsEmpty() throws {
        let fixture = makeStore()
        defer { cleanup(current: fixture.service, legacy: fixture.legacy) }
        try seed("legacy-value", service: fixture.legacy)

        XCTAssertEqual(fixture.store.string(for: key), "legacy-value")
    }

    func testCurrentSecretTakesPrecedenceOverLegacy() throws {
        let fixture = makeStore()
        defer { cleanup(current: fixture.service, legacy: fixture.legacy) }
        try seed("legacy-value", service: fixture.legacy)
        try seed("current-value", service: fixture.service)

        XCTAssertEqual(fixture.store.string(for: key), "current-value")
    }

    func testSetWritesOnlyCurrentService() throws {
        let fixture = makeStore()
        defer { cleanup(current: fixture.service, legacy: fixture.legacy) }
        try seed("legacy-value", service: fixture.legacy)

        XCTAssertTrue(fixture.store.set("current-value", for: key))
        XCTAssertEqual(readDirect(service: fixture.service).value, "current-value")
        XCTAssertEqual(readDirect(service: fixture.legacy).value, "legacy-value")
    }

    func testRemoveDeletesCurrentAndLegacySecrets() throws {
        let fixture = makeStore()
        defer { cleanup(current: fixture.service, legacy: fixture.legacy) }
        try seed("legacy-value", service: fixture.legacy)
        try seed("current-value", service: fixture.service)

        XCTAssertTrue(fixture.store.remove(key))
        XCTAssertEqual(readDirect(service: fixture.service).status, errSecItemNotFound)
        XCTAssertEqual(readDirect(service: fixture.legacy).status, errSecItemNotFound)
    }

    private func makeStore() -> (store: KeychainSecretsStore, service: String, legacy: String) {
        let suffix = UUID().uuidString
        let service = "com.lyromorph.tests.current.\(suffix)"
        let legacy = "com.lyromorph.tests.legacy.\(suffix)"
        return (KeychainSecretsStore(service: service, legacyService: legacy), service, legacy)
    }

    private func seed(_ value: String, service: String) throws {
        SecItemDelete(baseQuery(service: service) as CFDictionary)
        var query = baseQuery(service: service)
        query[kSecValueData as String] = Data(value.utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }

    private func readDirect(service: String) -> (status: OSStatus, value: String?) {
        var query = baseQuery(service: service)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return (status, nil) }
        return (status, String(data: data, encoding: .utf8))
    }

    private func cleanup(service: String) {
        SecItemDelete(baseQuery(service: service) as CFDictionary)
    }

    private func cleanup(current: String, legacy: String) {
        SecItemDelete(baseQuery(service: current) as CFDictionary)
        SecItemDelete(baseQuery(service: legacy) as CFDictionary)
    }

    private func baseQuery(service: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue
        ]
    }
}
