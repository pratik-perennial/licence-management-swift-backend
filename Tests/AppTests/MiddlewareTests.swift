import XCTVapor
import Vapor
@testable import App

final class MiddlewareTests: XCTestCase {
    
    var app: Application!
    
    override func setUp() async throws {
        app = try TestUtilities.createTestApp()
    }
    
    override func tearDown() async throws {
        // App will be cleaned up automatically
    }
    
    // MARK: - JWT Auth Middleware Tests
    
    func testJWTAuthMiddlewareWithValidToken() async throws {
        let adminUser = try await TestUtilities.createAdminUser(on: app.db)
        let token = try TestUtilities.generateJWTToken(for: adminUser, on: app)
        
        try await app.test(.GET, "/api/v1/admin/dashboard", headers: [
            "Authorization": "Bearer \(token)"
        ], afterResponse: { res in
            // Should pass JWT middleware (but may fail on admin middleware if not admin)
            XCTAssertNotEqual(res.status, .unauthorized)
        })
    }
    
    func testJWTAuthMiddlewareWithoutToken() async throws {
        try await app.test(.GET, "/api/v1/admin/dashboard", afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
    
    func testJWTAuthMiddlewareWithInvalidToken() async throws {
        try await app.test(.GET, "/api/v1/admin/dashboard", headers: [
            "Authorization": "Bearer invalid-token-12345"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
    
    func testJWTAuthMiddlewareWithExpiredToken() async throws {
        // Create a token with very short expiration
        let adminUser = try await TestUtilities.createAdminUser(on: app.db)
        let payload = JWTPayload(id: adminUser.id!, email: adminUser.email, role: adminUser.role.rawValue, expirationTime: -3600) // Expired 1 hour ago
        let expiredToken = try app.jwt.signers.sign(payload)
        
        try await app.test(.GET, "/api/v1/admin/dashboard", headers: [
            "Authorization": "Bearer \(expiredToken)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
    
    // MARK: - Admin Middleware Tests
    
    func testAdminMiddlewareWithAdminUser() async throws {
        let adminUser = try await TestUtilities.createAdminUser(on: app.db)
        let token = try TestUtilities.generateJWTToken(for: adminUser, on: app)
        
        try await app.test(.GET, "/api/v1/admin/dashboard", headers: [
            "Authorization": "Bearer \(token)"
        ], afterResponse: { res in
            // Should pass both JWT and Admin middleware
            XCTAssertNotEqual(res.status, .forbidden)
            XCTAssertNotEqual(res.status, .unauthorized)
        })
    }
    
    func testAdminMiddlewareWithCustomerUser() async throws {
        let (customerUser, _) = try await TestUtilities.createCustomerUser(on: app.db)
        let token = try TestUtilities.generateJWTToken(for: customerUser, on: app)
        
        try await app.test(.GET, "/api/v1/admin/dashboard", headers: [
            "Authorization": "Bearer \(token)"
        ], afterResponse: { res in
            // Should pass JWT but fail Admin middleware
            XCTAssertEqual(res.status, .forbidden)
        })
    }
    
    // MARK: - Customer Middleware Tests
    
    func testCustomerMiddlewareWithCustomerUser() async throws {
        let (customerUser, _) = try await TestUtilities.createCustomerUser(on: app.db)
        let token = try TestUtilities.generateJWTToken(for: customerUser, on: app)
        
        try await app.test(.GET, "/api/v1/customer/subscription", headers: [
            "Authorization": "Bearer \(token)"
        ], afterResponse: { res in
            // Should pass both JWT and Customer middleware (may return not found if no subscription)
            XCTAssertNotEqual(res.status, .forbidden)
            XCTAssertNotEqual(res.status, .unauthorized)
        })
    }
    
    func testCustomerMiddlewareWithAdminUser() async throws {
        let adminUser = try await TestUtilities.createAdminUser(on: app.db)
        let token = try TestUtilities.generateJWTToken(for: adminUser, on: app)
        
        try await app.test(.GET, "/api/v1/customer/subscription", headers: [
            "Authorization": "Bearer \(token)"
        ], afterResponse: { res in
            // Should pass JWT but fail Customer middleware
            XCTAssertEqual(res.status, .forbidden)
        })
    }
    
    // MARK: - API Key Middleware Tests
    
    func testAPIKeyMiddlewareWithValidKey() async throws {
        let (customerUser, _) = try await TestUtilities.createCustomerUser(on: app.db)
        customerUser.apiKey = "sk-sdk-test-key-12345"
        try await customerUser.save(on: app.db)
        
        try await app.test(.GET, "/sdk/v1/subscription", headers: [
            "X-API-Key": "sk-sdk-test-key-12345"
        ], afterResponse: { res in
            // Should pass API key middleware (may return not found if no subscription)
            XCTAssertNotEqual(res.status, .unauthorized)
        })
    }
    
    func testAPIKeyMiddlewareWithoutKey() async throws {
        try await app.test(.GET, "/sdk/v1/subscription", afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
    
    func testAPIKeyMiddlewareWithInvalidKey() async throws {
        try await app.test(.GET, "/sdk/v1/subscription", headers: [
            "X-API-Key": "invalid-key-12345"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
    
    func testAPIKeyMiddlewareWithAdminUser() async throws {
        let adminUser = try await TestUtilities.createAdminUser(on: app.db)
        adminUser.apiKey = "sk-sdk-admin-key"
        try await adminUser.save(on: app.db)
        
        try await app.test(.GET, "/sdk/v1/subscription", headers: [
            "X-API-Key": "sk-sdk-admin-key"
        ], afterResponse: { res in
            // API key middleware should reject admin users
            XCTAssertEqual(res.status, .forbidden)
        })
    }
    
    func testAPIKeyMiddlewareWithNonExistentKey() async throws {
        try await app.test(.GET, "/sdk/v1/subscription", headers: [
            "X-API-Key": "sk-sdk-nonexistent-key-12345"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
}

extension MiddlewareTests {
    static var allTests = [
        ("testJWTAuthMiddlewareWithValidToken", testJWTAuthMiddlewareWithValidToken),
        ("testJWTAuthMiddlewareWithoutToken", testJWTAuthMiddlewareWithoutToken),
        ("testJWTAuthMiddlewareWithInvalidToken", testJWTAuthMiddlewareWithInvalidToken),
        ("testJWTAuthMiddlewareWithExpiredToken", testJWTAuthMiddlewareWithExpiredToken),
        ("testAdminMiddlewareWithAdminUser", testAdminMiddlewareWithAdminUser),
        ("testAdminMiddlewareWithCustomerUser", testAdminMiddlewareWithCustomerUser),
        ("testCustomerMiddlewareWithCustomerUser", testCustomerMiddlewareWithCustomerUser),
        ("testCustomerMiddlewareWithAdminUser", testCustomerMiddlewareWithAdminUser),
        ("testAPIKeyMiddlewareWithValidKey", testAPIKeyMiddlewareWithValidKey),
        ("testAPIKeyMiddlewareWithoutKey", testAPIKeyMiddlewareWithoutKey),
        ("testAPIKeyMiddlewareWithInvalidKey", testAPIKeyMiddlewareWithInvalidKey),
        ("testAPIKeyMiddlewareWithAdminUser", testAPIKeyMiddlewareWithAdminUser),
        ("testAPIKeyMiddlewareWithNonExistentKey", testAPIKeyMiddlewareWithNonExistentKey),
    ]
}

