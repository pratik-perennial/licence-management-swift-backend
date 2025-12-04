import XCTVapor
import Vapor
@testable import App

final class SubscriptionControllerTests: XCTestCase {
    
    var app: Application!
    var adminToken: String!
    var customerToken: String!
    var adminUser: User!
    var customerUser: User!
    var customer: Customer!
    
    override func setUp() async throws {
        app = try TestUtilities.createTestApp()
        
        // Create admin user and get token
        adminUser = try await TestUtilities.createAdminUser(on: app.db)
        adminToken = try TestUtilities.generateJWTToken(for: adminUser, on: app)
        
        // Create customer user and get token
        (customerUser, customer) = try await TestUtilities.createCustomerUser(on: app.db)
        customerToken = try TestUtilities.generateJWTToken(for: customerUser, on: app)
    }
    
    override func tearDown() async throws {
        // App will be cleaned up automatically
    }
    
    // MARK: - Admin: List Subscriptions Tests
    
    func testListSubscriptionsSuccess() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db)
        _ = try await TestUtilities.createSubscription(on: app.db, customerID: customer.id!, packID: pack.id!, status: .active)
        
        try await app.test(.GET, "/api/v1/admin/subscriptions", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(PaginatedResponse<SubscriptionResponse>.self)
            XCTAssertTrue(response.success)
            XCTAssertGreaterThanOrEqual(response.data.count, 1)
        })
    }
    
    func testListSubscriptionsWithStatusFilter() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db)
        _ = try await TestUtilities.createSubscription(on: app.db, customerID: customer.id!, packID: pack.id!, status: .active)
        _ = try await TestUtilities.createSubscription(on: app.db, customerID: customer.id!, packID: pack.id!, status: .requested)
        
        try await app.test(.GET, "/api/v1/admin/subscriptions?status=active", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(PaginatedResponse<SubscriptionResponse>.self)
            XCTAssertTrue(response.success)
            XCTAssertTrue(response.data.allSatisfy { $0.status == "active" })
        })
    }
    
    // MARK: - Admin: Approve Subscription Tests
    
    func testApproveSubscriptionSuccess() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db)
        let subscription = try await TestUtilities.createSubscription(on: app.db, customerID: customer.id!, packID: pack.id!, status: .requested)
        
        try await app.test(.POST, "/api/v1/admin/subscriptions/\(subscription.id!)/approve", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(SuccessResponse.self)
            XCTAssertTrue(response.success)
            
            // Verify subscription is approved
            let updatedSubscription = try await Subscription.find(subscription.id!, on: app.db)
            XCTAssertEqual(updatedSubscription?.status, .approved)
            XCTAssertNotNil(updatedSubscription?.approvedAt)
        })
    }
    
    func testApproveNonRequestedSubscription() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db)
        let subscription = try await TestUtilities.createSubscription(on: app.db, customerID: customer.id!, packID: pack.id!, status: .active)
        
        try await app.test(.POST, "/api/v1/admin/subscriptions/\(subscription.id!)/approve", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .badRequest)
        })
    }
    
    // MARK: - Admin: Assign Subscription Tests
    
    func testAssignSubscriptionSuccess() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db)
        
        try await app.test(.POST, "/api/v1/admin/customers/\(customer.id!)/assign-subscription", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            try req.content.encode([
                "packId": pack.id!.uuidString
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(SuccessResponse.self)
            XCTAssertTrue(response.success)
            
            // Verify subscription was created and activated
            let allSubscriptions = try await Subscription.query(on: app.db).all()
            let subscription = allSubscriptions.first { sub in
                sub.$customer.id == customer.id! && sub.status == .active
            }
            XCTAssertNotNil(subscription)
            if let sub = subscription {
                XCTAssertNotNil(sub.assignedAt)
                XCTAssertNotNil(sub.expiresAt)
            }
        })
    }
    
    func testAssignSubscriptionWithActiveSubscription() async throws {
        let pack1 = try await TestUtilities.createSubscriptionPack(on: app.db, sku: "PACK-1")
        let pack2 = try await TestUtilities.createSubscriptionPack(on: app.db, sku: "PACK-2")
        
        // Create existing active subscription
        _ = try await TestUtilities.createSubscription(on: app.db, customerID: customer.id!, packID: pack1.id!, status: .active)
        
        try await app.test(.POST, "/api/v1/admin/customers/\(customer.id!)/assign-subscription", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            try req.content.encode([
                "packId": pack2.id!.uuidString
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .badRequest)
        })
    }
    
    func testAssignSubscriptionToNonExistentCustomer() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db)
        let fakeCustomerID = UUID()
        
        try await app.test(.POST, "/api/v1/admin/customers/\(fakeCustomerID)/assign-subscription", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            try req.content.encode([
                "packId": pack.id!.uuidString
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .notFound)
        })
    }
    
    // MARK: - Admin: Unassign Subscription Tests
    
    func testUnassignSubscriptionSuccess() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db)
        let subscription = try await TestUtilities.createSubscription(on: app.db, customerID: customer.id!, packID: pack.id!, status: .active)
        
        try await app.test(.DELETE, "/api/v1/admin/customers/\(customer.id!)/subscription/\(subscription.id!)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(SuccessResponse.self)
            XCTAssertTrue(response.success)
            
            // Verify subscription is deactivated
            let updatedSubscription = try await Subscription.find(subscription.id!, on: app.db)
            XCTAssertEqual(updatedSubscription?.status, .inactive)
            XCTAssertNotNil(updatedSubscription?.deactivatedAt)
        })
    }
    
    // MARK: - Customer: Get Current Subscription Tests
    
    func testGetCurrentSubscriptionSuccess() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db)
        _ = try await TestUtilities.createSubscription(on: app.db, customerID: customer.id!, packID: pack.id!, status: .active)
        
        try await app.test(.GET, "/api/v1/customer/subscription", headers: [
            "Authorization": "Bearer \(customerToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(CustomerSubscriptionResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.subscription.status, "active")
        })
    }
    
    func testGetCurrentSubscriptionNotFound() async throws {
        try await app.test(.GET, "/api/v1/customer/subscription", headers: [
            "Authorization": "Bearer \(customerToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .notFound)
        })
    }
    
    // MARK: - Customer: Request Subscription Tests
    
    func testRequestSubscriptionSuccess() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db, sku: "TEST-SKU")
        
        try await app.test(.POST, "/api/v1/customer/subscription", headers: [
            "Authorization": "Bearer \(customerToken!)"
        ], beforeRequest: { req in
            try req.content.encode([
                "sku": "TEST-SKU"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(SubscriptionCreateResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.subscription.status, "requested")
        })
    }
    
    func testRequestSubscriptionWithActiveSubscription() async throws {
        let pack1 = try await TestUtilities.createSubscriptionPack(on: app.db, sku: "PACK-1")
        let pack2 = try await TestUtilities.createSubscriptionPack(on: app.db, sku: "PACK-2")
        
        // Create existing active subscription
        _ = try await TestUtilities.createSubscription(on: app.db, customerID: customer.id!, packID: pack1.id!, status: .active)
        
        try await app.test(.POST, "/api/v1/customer/subscription", headers: [
            "Authorization": "Bearer \(customerToken!)"
        ], beforeRequest: { req in
            try req.content.encode([
                "sku": "PACK-2"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .badRequest)
        })
    }
    
    func testRequestSubscriptionWithInvalidSKU() async throws {
        try await app.test(.POST, "/api/v1/customer/subscription", headers: [
            "Authorization": "Bearer \(customerToken!)"
        ], beforeRequest: { req in
            try req.content.encode([
                "sku": "INVALID-SKU"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .notFound)
        })
    }
    
    // MARK: - Customer: Deactivate Subscription Tests
    
    func testDeactivateSubscriptionSuccess() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db)
        _ = try await TestUtilities.createSubscription(on: app.db, customerID: customer.id!, packID: pack.id!, status: .active)
        
        try await app.test(.DELETE, "/api/v1/customer/subscription", headers: [
            "Authorization": "Bearer \(customerToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(DeactivateResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertNotNil(response.deactivatedAt)
        })
    }
    
    func testDeactivateSubscriptionNotFound() async throws {
        try await app.test(.DELETE, "/api/v1/customer/subscription", headers: [
            "Authorization": "Bearer \(customerToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .notFound)
        })
    }
    
    // MARK: - Customer: Subscription History Tests
    
    func testGetSubscriptionHistorySuccess() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db)
        _ = try await TestUtilities.createSubscription(on: app.db, customerID: customer.id!, packID: pack.id!, status: .active)
        _ = try await TestUtilities.createSubscription(on: app.db, customerID: customer.id!, packID: pack.id!, status: .inactive)
        
        try await app.test(.GET, "/api/v1/customer/subscription-history", headers: [
            "Authorization": "Bearer \(customerToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(SubscriptionHistoryResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertGreaterThanOrEqual(response.history.count, 2)
        })
    }
    
    func testGetSubscriptionHistoryWithPagination() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db)
        
        // Create multiple subscriptions
        for _ in 1...5 {
            _ = try await TestUtilities.createSubscription(on: app.db, customerID: customer.id!, packID: pack.id!, status: .inactive)
        }
        
        try await app.test(.GET, "/api/v1/customer/subscription-history?page=1&limit=2", headers: [
            "Authorization": "Bearer \(customerToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(SubscriptionHistoryResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.history.count, 2)
            XCTAssertEqual(response.pagination.page, 1)
            XCTAssertEqual(response.pagination.limit, 2)
        })
    }
    
    // MARK: - SDK: Request Subscription Tests
    
    func testSDKRequestSubscriptionSuccess() async throws {
        // Set up API key for customer
        customerUser.apiKey = "sk-sdk-test-key-12345"
        try await customerUser.save(on: app.db)
        
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db, sku: "SDK-PACK")
        
        try await app.test(.POST, "/sdk/v1/subscription", headers: [
            "X-API-Key": "sk-sdk-test-key-12345"
        ], beforeRequest: { req in
            try req.content.encode([
                "pack_sku": "SDK-PACK"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(SubscriptionCreateResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.subscription.status, "requested")
        })
    }
    
    func testSDKRequestSubscriptionWithoutAPIKey() async throws {
        try await app.test(.POST, "/sdk/v1/subscription", beforeRequest: { req in
            try req.content.encode([
                "pack_sku": "SDK-PACK"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
}

extension SubscriptionControllerTests {
    static var allTests = [
        ("testListSubscriptionsSuccess", testListSubscriptionsSuccess),
        ("testListSubscriptionsWithStatusFilter", testListSubscriptionsWithStatusFilter),
        ("testApproveSubscriptionSuccess", testApproveSubscriptionSuccess),
        ("testApproveNonRequestedSubscription", testApproveNonRequestedSubscription),
        ("testAssignSubscriptionSuccess", testAssignSubscriptionSuccess),
        ("testAssignSubscriptionWithActiveSubscription", testAssignSubscriptionWithActiveSubscription),
        ("testAssignSubscriptionToNonExistentCustomer", testAssignSubscriptionToNonExistentCustomer),
        ("testUnassignSubscriptionSuccess", testUnassignSubscriptionSuccess),
        ("testGetCurrentSubscriptionSuccess", testGetCurrentSubscriptionSuccess),
        ("testGetCurrentSubscriptionNotFound", testGetCurrentSubscriptionNotFound),
        ("testRequestSubscriptionSuccess", testRequestSubscriptionSuccess),
        ("testRequestSubscriptionWithActiveSubscription", testRequestSubscriptionWithActiveSubscription),
        ("testRequestSubscriptionWithInvalidSKU", testRequestSubscriptionWithInvalidSKU),
        ("testDeactivateSubscriptionSuccess", testDeactivateSubscriptionSuccess),
        ("testDeactivateSubscriptionNotFound", testDeactivateSubscriptionNotFound),
        ("testGetSubscriptionHistorySuccess", testGetSubscriptionHistorySuccess),
        ("testGetSubscriptionHistoryWithPagination", testGetSubscriptionHistoryWithPagination),
        ("testSDKRequestSubscriptionSuccess", testSDKRequestSubscriptionSuccess),
        ("testSDKRequestSubscriptionWithoutAPIKey", testSDKRequestSubscriptionWithoutAPIKey),
    ]
}

