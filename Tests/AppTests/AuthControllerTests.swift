import XCTVapor
import Vapor
@testable import App

final class AuthControllerTests: XCTestCase {
    
    var app: Application!
    
    override func setUp() async throws {
        app = try TestUtilities.createTestApp()
    }
    
    override func tearDown() async throws {
        // App will be cleaned up automatically
    }
    
    // MARK: - Admin Login Tests
    
    func testAdminLoginSuccess() async throws {
        // Create admin user
        let adminUser = try await TestUtilities.createAdminUser(on: app.db)
        
        // Test login
        try await app.test(.POST, "/api/admin/login", beforeRequest: { req in
            try req.content.encode([
                "email": "admin@test.com",
                "password": "admin123"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(LoginResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertNotNil(response.token)
            XCTAssertEqual(response.email, "admin@test.com")
        })
    }
    
    func testAdminLoginWithInvalidCredentials() async throws {
        try await app.test(.POST, "/api/admin/login", beforeRequest: { req in
            try req.content.encode([
                "email": "admin@test.com",
                "password": "wrongpassword"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
    
    func testAdminLoginWithNonExistentUser() async throws {
        try await app.test(.POST, "/api/admin/login", beforeRequest: { req in
            try req.content.encode([
                "email": "nonexistent@test.com",
                "password": "password123"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
    
    func testAdminLoginWithCustomerUser() async throws {
        // Create customer user
        let (customerUser, _) = try await TestUtilities.createCustomerUser(on: app.db)
        
        try await app.test(.POST, "/api/admin/login", beforeRequest: { req in
            try req.content.encode([
                "email": customerUser.email,
                "password": "customer123"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
    
    // MARK: - Customer Login Tests
    
    func testCustomerLoginSuccess() async throws {
        // Create customer user
        let (customerUser, customer) = try await TestUtilities.createCustomerUser(on: app.db)
        
        try await app.test(.POST, "/api/customer/login", beforeRequest: { req in
            try req.content.encode([
                "email": customerUser.email,
                "password": "customer123"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(LoginResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertNotNil(response.token)
            XCTAssertEqual(response.email, customerUser.email)
            XCTAssertEqual(response.name, customer.name)
            XCTAssertEqual(response.phone, customer.phone)
        })
    }
    
    func testCustomerLoginWithInvalidCredentials() async throws {
        try await app.test(.POST, "/api/customer/login", beforeRequest: { req in
            try req.content.encode([
                "email": "customer@test.com",
                "password": "wrongpassword"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
    
    func testCustomerLoginWithAdminUser() async throws {
        // Create admin user
        let adminUser = try await TestUtilities.createAdminUser(on: app.db)
        
        try await app.test(.POST, "/api/customer/login", beforeRequest: { req in
            try req.content.encode([
                "email": adminUser.email,
                "password": "admin123"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
    
    // MARK: - Customer Signup Tests
    
    func testCustomerSignupSuccess() async throws {
        try await app.test(.POST, "/api/customer/signup", beforeRequest: { req in
            try req.content.encode([
                "name": "New Customer",
                "email": "newcustomer@test.com",
                "password": "password123",
                "phone": "9876543210"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(SignupResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertNotNil(response.token)
            XCTAssertEqual(response.name, "New Customer")
            XCTAssertEqual(response.phone, "9876543210")
        })
    }
    
    func testCustomerSignupWithExistingEmail() async throws {
        // Create existing customer
        let (existingUser, _) = try await TestUtilities.createCustomerUser(on: app.db, email: "existing@test.com")
        
        try await app.test(.POST, "/api/customer/signup", beforeRequest: { req in
            try req.content.encode([
                "name": "Another Customer",
                "email": existingUser.email,
                "password": "password123",
                "phone": "9876543210"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .badRequest)
        })
    }
    
    // MARK: - SDK Authentication Tests
    
    func testSDKAuthSuccess() async throws {
        // Create customer user
        let (customerUser, customer) = try await TestUtilities.createCustomerUser(on: app.db)
        
        try await app.test(.POST, "/sdk/auth/login", beforeRequest: { req in
            try req.content.encode([
                "email": customerUser.email,
                "password": "customer123"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(SDKAuthResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertNotNil(response.apiKey)
            XCTAssertTrue(response.apiKey.hasPrefix("sk-sdk-"))
            XCTAssertEqual(response.name, customer.name)
        })
    }
    
    func testSDKAuthWithExistingAPIKey() async throws {
        // Create customer user with existing API key
        let (customerUser, _) = try await TestUtilities.createCustomerUser(on: app.db)
        customerUser.apiKey = "sk-sdk-existing-key-12345"
        try await customerUser.save(on: app.db)
        
        try await app.test(.POST, "/sdk/auth/login", beforeRequest: { req in
            try req.content.encode([
                "email": customerUser.email,
                "password": "customer123"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(SDKAuthResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.apiKey, "sk-sdk-existing-key-12345")
        })
    }
    
    func testSDKAuthWithAdminUser() async throws {
        // Create admin user
        let adminUser = try await TestUtilities.createAdminUser(on: app.db)
        
        try await app.test(.POST, "/sdk/auth/login", beforeRequest: { req in
            try req.content.encode([
                "email": adminUser.email,
                "password": "admin123"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
    
    func testSDKAuthWithInvalidCredentials() async throws {
        try await app.test(.POST, "/sdk/auth/login", beforeRequest: { req in
            try req.content.encode([
                "email": "customer@test.com",
                "password": "wrongpassword"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
}

extension AuthControllerTests {
    static var allTests = [
        ("testAdminLoginSuccess", testAdminLoginSuccess),
        ("testAdminLoginWithInvalidCredentials", testAdminLoginWithInvalidCredentials),
        ("testAdminLoginWithNonExistentUser", testAdminLoginWithNonExistentUser),
        ("testAdminLoginWithCustomerUser", testAdminLoginWithCustomerUser),
        ("testCustomerLoginSuccess", testCustomerLoginSuccess),
        ("testCustomerLoginWithInvalidCredentials", testCustomerLoginWithInvalidCredentials),
        ("testCustomerLoginWithAdminUser", testCustomerLoginWithAdminUser),
        ("testCustomerSignupSuccess", testCustomerSignupSuccess),
        ("testCustomerSignupWithExistingEmail", testCustomerSignupWithExistingEmail),
        ("testSDKAuthSuccess", testSDKAuthSuccess),
        ("testSDKAuthWithExistingAPIKey", testSDKAuthWithExistingAPIKey),
        ("testSDKAuthWithAdminUser", testSDKAuthWithAdminUser),
        ("testSDKAuthWithInvalidCredentials", testSDKAuthWithInvalidCredentials),
    ]
}

