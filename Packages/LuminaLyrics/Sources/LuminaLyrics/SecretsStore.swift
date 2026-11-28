import Foundation
import Security

public enum SecretKey: String, Sendable {
    case mediaUserToken = "media-user-token"
    case llmAPIKey = "llm-api-key"
    case llmBaseURL = "llm-base-url"
}

public protocol SecretsStore: Sendable {
    func string(for key: SecretKey) async -> String?
    @discardableResult func set(_ value: String, for key: SecretKey) async -> Bool
    @discardableResult func remove(_ key: SecretKey) async -> Bool
}

public final class KeychainSecretsStore: SecretsStore {
    private let service: String
    private let legacyService: String
    public init() {
        service = "com.lyromorph.music.secrets"
        legacyService = "com.lumina.music.secrets"
    }

    init(service: String, legacyService: String) {
        self.service = service
        self.legacyService = legacyService
    }

    public func string(for key: SecretKey) -> String? {
        if let value = readValue(for: key, service: service) { return value }
        return readValue(for: key, service: legacyService)
    }

    private func readValue(for key: SecretKey, service: String) -> String? {
        var query = baseQuery(key, service: service)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    @discardableResult
    public func set(_ value: String, for key: SecretKey) -> Bool {
        let data = Data(value.utf8)
        var query = baseQuery(key, service: service)
        let update = [kSecValueData as String: data]
        let status = SecItemUpdate(query as CFDictionary, update as CFDictionary)
        if status == errSecSuccess { return true }
        guard status == errSecItemNotFound else { return false }
        query[kSecValueData as String] = data
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    @discardableResult
    public func remove(_ key: SecretKey) -> Bool {
        let currentStatus = SecItemDelete(baseQuery(key, service: service) as CFDictionary)
        let legacyStatus = SecItemDelete(baseQuery(key, service: legacyService) as CFDictionary)
        return (currentStatus == errSecSuccess || currentStatus == errSecItemNotFound) &&
            (legacyStatus == errSecSuccess || legacyStatus == errSecItemNotFound)
    }

    private func baseQuery(_ key: SecretKey, service: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key.rawValue
        ]
    }
}

public actor InMemorySecretsStore: SecretsStore {
    private var values: [SecretKey: String] = [:]
    public init() {}
    public func string(for key: SecretKey) -> String? { values[key] }
    @discardableResult
    public func set(_ value: String, for key: SecretKey) -> Bool {
        values[key] = value
        return true
    }
    @discardableResult
    public func remove(_ key: SecretKey) -> Bool {
        values.removeValue(forKey: key)
        return true
    }
}
