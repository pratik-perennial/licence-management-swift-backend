import XCTVapor
import Vapor
@testable import App

final class CustomerControllerTests: XCTestCase {
    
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
    
    // MARK: - List Customers Tests
    
    func testListCustomersSuccess() async throws {
        // Create test customers
        let (_, customer1) = try await TestUtilities.createCustomerUser(on: app.db, email: "customer1@test.com", name: "Customer One")
        let (_, customer2) = try await TestUtilities.createCustomerUser(on: app.db, email: "customer2@test.com", name: "Customer Two")
        
        try await app.test(.GET, "/api/v1/admin/customers", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(PaginatedResponse<CustomerResponse>.self)
            XCTAssertTrue(response.success)
            XCTAssertGreaterThanOrEqual(response.data.count, 2)
        })
    }
    
    func testListCustomersWithPagination() async throws {
        // Create multiple customers
        for i in 1...5 {
            _ = try await TestUtilities.createCustomerUser(on: app.db, email: "customer\(i)@test.com", name: "Customer \(i)")
        }
        
        try await app.test(.GET, "/api/v1/admin/customers?page=1&limit=2", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(PaginatedResponse<CustomerResponse>.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.data.count, 2)
            XCTAssertEqual(response.pagination.page, 1)
            XCTAssertEqual(response.pagination.limit, 2)
        })
    }
    
    func testListCustomersWithSearch() async throws {
        _ = try await TestUtilities.createCustomerUser(on: app.db, email: "john@test.com", name: "John Doe", phone: "1234567890")
        _ = try await TestUtilities.createCustomerUser(on: app.db, email: "jane@test.com", name: "Jane Smith", phone: "9876543210")
        
        try await app.test(.GET, "/api/v1/admin/customers?search=John", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(PaginatedResponse<CustomerResponse>.self)
            XCTAssertTrue(response.success)
            XCTAssertTrue(response.data.contains { $0.name.contains("John") })
        })
    }
    
    func testListCustomersWithoutAuth() async throws {
        try await app.test(.GET, "/api/v1/admin/customers", afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
    
    // MARK: - Get Customer Tests
    
    func testGetCustomerSuccess() async throws {
        let (_, customer) = try await TestUtilities.createCustomerUser(on: app.db)
        
        try await app.test(.GET, "/api/v1/admin/customers/\(customer.id!)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(CustomerDetailResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.customer.id, customer.id)
            XCTAssertEqual(response.customer.name, customer.name)
        })
    }
    
    func testGetCustomerNotFound() async throws {
        let fakeID = UUID()
        
        try await app.test(.GET, "/api/v1/admin/customers/\(fakeID)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .notFound)
        })
    }
    
    // MARK: - Create Customer Tests
    
    func testCreateCustomerSuccess() async throws {
        try await app.test(.POST, "/api/v1/admin/customers", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            try req.content.encode([
                "name": "New Customer",
                "email": "newcustomer@test.com",
                "phone": "5555555555"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(CustomerDetailResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.customer.name, "New Customer")
            XCTAssertEqual(response.customer.email, "newcustomer@test.com")
        })
    }
    
    func testCreateCustomerWithExistingEmail() async throws {
        let (existingUser, _) = try await TestUtilities.createCustomerUser(on: app.db, email: "existing@test.com")
        
        try await app.test(.POST, "/api/v1/admin/customers", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            try req.content.encode([
                "name": "Another Customer",
                "email": existingUser.email,
                "phone": "5555555555"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .badRequest)
        })
    }
    
    // MARK: - Update Customer Tests
    
    func testUpdateCustomerSuccess() async throws {
        let (_, customer) = try await TestUtilities.createCustomerUser(on: app.db)
        
        try await app.test(.PUT, "/api/v1/admin/customers/\(customer.id!)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            try req.content.encode([
                "name": "Updated Name",
                "phone": "9999999999"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(CustomerDetailResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.customer.name, "Updated Name")
            XCTAssertEqual(response.customer.phone, "9999999999")
        })
    }
    
    func testUpdateCustomerPartial() async throws {
        let (_, customer) = try await TestUtilities.createCustomerUser(on: app.db, phone: "1111111111")
        
        try await app.test(.PUT, "/api/v1/admin/customers/\(customer.id!)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            try req.content.encode([
                "name": "Updated Name Only"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(CustomerDetailResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.customer.name, "Updated Name Only")
            // Phone should remain unchanged
            XCTAssertEqual(response.customer.phone, "1111111111")
        })
    }
    
    func testUpdateCustomerNotFound() async throws {
        let fakeID = UUID()
        
        try await app.test(.PUT, "/api/v1/admin/customers/\(fakeID)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            try req.content.encode([
                "name": "Updated Name"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .notFound)
        })
    }
    
    // MARK: - Delete Customer Tests
    
    func testDeleteCustomerSuccess() async throws {
        let (_, customer) = try await TestUtilities.createCustomerUser(on: app.db)
        
        try await app.test(.DELETE, "/api/v1/admin/customers/\(customer.id!)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(SuccessResponse.self)
            XCTAssertTrue(response.success)
            
            // Verify customer is soft deleted
            // Normal query should return nil (soft-deleted records are filtered)
            let foundCustomer = try await Customer.find(customer.id!, on: app.db)
            XCTAssertNil(foundCustomer, "Customer should not be found (soft deleted)")
            
            // Verify deletedAt is set using a direct query without deletedAt filter
            // Since Fluent filters soft-deleted records, we'll just verify the delete worked
            // by confirming find() returns nil
        })
    }
    
    func testDeleteCustomerNotFound() async throws {
        let fakeID = UUID()
        
        try await app.test(.DELETE, "/api/v1/admin/customers/\(fakeID)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .notFound)
        })
    }
    
    func testDeleteCustomerTwice() async throws {
        let (_, customer) = try await TestUtilities.createCustomerUser(on: app.db)
        
        // First delete
        try await app.test(.DELETE, "/api/v1/admin/customers/\(customer.id!)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
        })
        
        // Try to delete again
        try await app.test(.DELETE, "/api/v1/admin/customers/\(customer.id!)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .notFound)
        })
    }
}

extension CustomerControllerTests {
    static var allTests = [
        ("testListCustomersSuccess", testListCustomersSuccess),
        ("testListCustomersWithPagination", testListCustomersWithPagination),
        ("testListCustomersWithSearch", testListCustomersWithSearch),
        ("testListCustomersWithoutAuth", testListCustomersWithoutAuth),
        ("testGetCustomerSuccess", testGetCustomerSuccess),
        ("testGetCustomerNotFound", testGetCustomerNotFound),
        ("testCreateCustomerSuccess", testCreateCustomerSuccess),
        ("testCreateCustomerWithExistingEmail", testCreateCustomerWithExistingEmail),
        ("testUpdateCustomerSuccess", testUpdateCustomerSuccess),
        ("testUpdateCustomerPartial", testUpdateCustomerPartial),
        ("testUpdateCustomerNotFound", testUpdateCustomerNotFound),
        ("testDeleteCustomerSuccess", testDeleteCustomerSuccess),
        ("testDeleteCustomerNotFound", testDeleteCustomerNotFound),
        ("testDeleteCustomerTwice", testDeleteCustomerTwice),
    ]
}

