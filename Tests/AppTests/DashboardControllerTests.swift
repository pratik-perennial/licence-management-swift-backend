import XCTVapor
import Vapor
@testable import App

final class DashboardControllerTests: XCTestCase {
    
    var app: Application!
    var adminToken: String!
    var adminUser: User!
    
    override func setUp() async throws {
        app = try TestUtilities.createTestApp()
        
        // Create admin user and get token
        adminUser = try await TestUtilities.createAdminUser(on: app.db)
        adminToken = try TestUtilities.generateJWTToken(for: adminUser, on: app)
    }
    
    override func tearDown() async throws {
        // App will be cleaned up automatically
    }
    
    func testGetDashboardSuccess() async throws {
        // Create test data
        let (_, customer1) = try await TestUtilities.createCustomerUser(on: app.db, email: "customer1@test.com")
        let (_, customer2) = try await TestUtilities.createCustomerUser(on: app.db, email: "customer2@test.com")
        
        let pack1 = try await TestUtilities.createSubscriptionPack(on: app.db, name: "Pack 1", sku: "PACK-1", price: 99.99)
        let pack2 = try await TestUtilities.createSubscriptionPack(on: app.db, name: "Pack 2", sku: "PACK-2", price: 199.99)
        
        // Create active subscription
        _ = try await TestUtilities.createSubscription(on: app.db, customerID: customer1.id!, packID: pack1.id!, status: .active)
        
        // Create requested subscription
        _ = try await TestUtilities.createSubscription(on: app.db, customerID: customer2.id!, packID: pack2.id!, status: .requested)
        
        try await app.test(.GET, "/api/v1/admin/dashboard", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(DashboardResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.data.totalCustomers, 2)
            XCTAssertEqual(response.data.activeSubscriptions, 1)
            XCTAssertEqual(response.data.pendingRequests, 1)
            XCTAssertGreaterThanOrEqual(response.data.totalRevenue, 99.99)
            XCTAssertFalse(response.data.recentActivities.isEmpty)
        })
    }
    
    func testGetDashboardWithNoData() async throws {
        try await app.test(.GET, "/api/v1/admin/dashboard", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(DashboardResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.data.totalCustomers, 0)
            XCTAssertEqual(response.data.activeSubscriptions, 0)
            XCTAssertEqual(response.data.pendingRequests, 0)
            XCTAssertEqual(response.data.totalRevenue, 0)
            XCTAssertTrue(response.data.recentActivities.isEmpty)
        })
    }
    
    func testGetDashboardWithoutAuth() async throws {
        try await app.test(.GET, "/api/v1/admin/dashboard", afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
    
    func testGetDashboardWithCustomerRole() async throws {
        // Create customer user
        let (customerUser, _) = try await TestUtilities.createCustomerUser(on: app.db)
        let customerToken = try TestUtilities.generateJWTToken(for: customerUser, on: app)
        
        try await app.test(.GET, "/api/v1/admin/dashboard", headers: [
            "Authorization": "Bearer \(customerToken)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .forbidden)
        })
    }
    
    func testGetDashboardRevenueCalculation() async throws {
        // Create customers and packs
        let (_, customer1) = try await TestUtilities.createCustomerUser(on: app.db, email: "customer1@test.com")
        let (_, customer2) = try await TestUtilities.createCustomerUser(on: app.db, email: "customer2@test.com")
        
        let pack1 = try await TestUtilities.createSubscriptionPack(on: app.db, name: "Pack 1", sku: "PACK-1", price: 100.0)
        let pack2 = try await TestUtilities.createSubscriptionPack(on: app.db, name: "Pack 2", sku: "PACK-2", price: 200.0)
        
        // Create active subscriptions
        _ = try await TestUtilities.createSubscription(on: app.db, customerID: customer1.id!, packID: pack1.id!, status: .active)
        _ = try await TestUtilities.createSubscription(on: app.db, customerID: customer2.id!, packID: pack2.id!, status: .active)
        
        try await app.test(.GET, "/api/v1/admin/dashboard", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(DashboardResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.data.totalRevenue, 300.0, accuracy: 0.01)
        })
    }
}

extension DashboardControllerTests {
    static var allTests = [
        ("testGetDashboardSuccess", testGetDashboardSuccess),
        ("testGetDashboardWithNoData", testGetDashboardWithNoData),
        ("testGetDashboardWithoutAuth", testGetDashboardWithoutAuth),
        ("testGetDashboardWithCustomerRole", testGetDashboardWithCustomerRole),
        ("testGetDashboardRevenueCalculation", testGetDashboardRevenueCalculation),
    ]
}

