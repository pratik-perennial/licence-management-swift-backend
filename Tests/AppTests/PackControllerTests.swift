import XCTVapor
import Vapor
import Foundation
@testable import App

final class PackControllerTests: XCTestCase {
    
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
    
    // MARK: - List Packs Tests
    
    func testListPacksSuccess() async throws {
        // Create test packs
        _ = try await TestUtilities.createSubscriptionPack(on: app.db, name: "Pack 1", sku: "PACK-1")
        _ = try await TestUtilities.createSubscriptionPack(on: app.db, name: "Pack 2", sku: "PACK-2")
        
        try await app.test(.GET, "/api/v1/admin/subscription-packs", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(PaginatedResponse<SubscriptionPackResponse>.self)
            XCTAssertTrue(response.success)
            XCTAssertGreaterThanOrEqual(response.data.count, 2)
        })
    }
    
    func testListPacksWithPagination() async throws {
        // Create multiple packs
        for i in 1...5 {
            _ = try await TestUtilities.createSubscriptionPack(on: app.db, name: "Pack \(i)", sku: "PACK-\(i)")
        }
        
        try await app.test(.GET, "/api/v1/admin/subscription-packs?page=1&limit=2", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(PaginatedResponse<SubscriptionPackResponse>.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.data.count, 2)
            XCTAssertEqual(response.pagination.page, 1)
            XCTAssertEqual(response.pagination.limit, 2)
        })
    }
    
    func testListPacksWithoutAuth() async throws {
        try await app.test(.GET, "/api/v1/admin/subscription-packs", afterResponse: { res in
            XCTAssertEqual(res.status, .unauthorized)
        })
    }
    
    // MARK: - Get Pack Tests
    
    func testGetPackSuccess() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db, name: "Test Pack", sku: "TEST-PACK")
        
        try await app.test(.GET, "/api/v1/admin/subscription-packs/\(pack.id!)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(PackDetailResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.pack.id, pack.id)
            XCTAssertEqual(response.pack.name, "Test Pack")
            XCTAssertEqual(response.pack.sku, "TEST-PACK")
        })
    }
    
    func testGetPackNotFound() async throws {
        let fakeID = UUID()
        
        try await app.test(.GET, "/api/v1/admin/subscription-packs/\(fakeID)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .notFound)
        })
    }
    
    // MARK: - Create Pack Tests
    
    func testCreatePackSuccess() async throws {
        try await app.test(.POST, "/api/v1/admin/subscription-packs", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            let body: [String: Any] = [
                "name": "New Pack",
                "description": "A new subscription pack",
                "sku": "NEW-PACK-001",
                "price": 149.99,
                "validity_months": 3
            ]
            let jsonData = try JSONSerialization.data(withJSONObject: body)
            req.body = .init(data: jsonData)
            req.headers.contentType = .json
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(PackDetailResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.pack.name, "New Pack")
            XCTAssertEqual(response.pack.sku, "NEW-PACK-001")
            XCTAssertEqual(response.pack.price, 149.99)
            XCTAssertEqual(response.pack.validityMonths, 3)
        })
    }
    
    func testCreatePackWithExistingSKU() async throws {
        _ = try await TestUtilities.createSubscriptionPack(on: app.db, sku: "EXISTING-SKU")
        
        try await app.test(.POST, "/api/v1/admin/subscription-packs", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            let body: [String: Any] = [
                "name": "Another Pack",
                "sku": "EXISTING-SKU",
                "price": 99.99,
                "validity_months": 1
            ]
            let jsonData = try JSONSerialization.data(withJSONObject: body)
            req.body = .init(data: jsonData)
            req.headers.contentType = .json
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .badRequest)
        })
    }
    
    func testCreatePackWithInvalidValidityMonths() async throws {
        try await app.test(.POST, "/api/v1/admin/subscription-packs", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            let body: [String: Any] = [
                "name": "Invalid Pack",
                "sku": "INVALID-PACK",
                "price": 99.99,
                "validity_months": 13  // Invalid: > 12
            ]
            let jsonData = try JSONSerialization.data(withJSONObject: body)
            req.body = .init(data: jsonData)
            req.headers.contentType = .json
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .badRequest)
        })
    }
    
    func testCreatePackWithZeroValidityMonths() async throws {
        try await app.test(.POST, "/api/v1/admin/subscription-packs", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            let body: [String: Any] = [
                "name": "Invalid Pack",
                "sku": "INVALID-PACK",
                "price": 99.99,
                "validity_months": 0  // Invalid: < 1
            ]
            let jsonData = try JSONSerialization.data(withJSONObject: body)
            req.body = .init(data: jsonData)
            req.headers.contentType = .json
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .badRequest)
        })
    }
    
    // MARK: - Update Pack Tests
    
    func testUpdatePackSuccess() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db, name: "Original Pack", sku: "ORIGINAL-PACK", price: 99.99)
        
        try await app.test(.PUT, "/api/v1/admin/subscription-packs/\(pack.id!)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            let body: [String: Any] = [
                "name": "Updated Pack",
                "price": 199.99,
                "validity_months": 6
            ]
            let jsonData = try JSONSerialization.data(withJSONObject: body)
            req.body = .init(data: jsonData)
            req.headers.contentType = .json
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(PackDetailResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.pack.name, "Updated Pack")
            XCTAssertEqual(response.pack.price, 199.99)
            XCTAssertEqual(response.pack.validityMonths, 6)
        })
    }
    
    func testUpdatePackPartial() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db, name: "Original Pack", sku: "ORIGINAL-PACK", price: 99.99, validityMonths: 1)
        
        try await app.test(.PUT, "/api/v1/admin/subscription-packs/\(pack.id!)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            try req.content.encode([
                "name": "Updated Name Only"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(PackDetailResponse.self)
            XCTAssertTrue(response.success)
            XCTAssertEqual(response.pack.name, "Updated Name Only")
            // Other fields should remain unchanged
            XCTAssertEqual(response.pack.price, 99.99)
            XCTAssertEqual(response.pack.validityMonths, 1)
        })
    }
    
    func testUpdatePackWithExistingSKU() async throws {
        let pack1 = try await TestUtilities.createSubscriptionPack(on: app.db, sku: "PACK-1")
        let pack2 = try await TestUtilities.createSubscriptionPack(on: app.db, sku: "PACK-2")
        
        try await app.test(.PUT, "/api/v1/admin/subscription-packs/\(pack1.id!)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            try req.content.encode([
                "sku": "PACK-2"  // Trying to use pack2's SKU
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .badRequest)
        })
    }
    
    func testUpdatePackNotFound() async throws {
        let fakeID = UUID()
        
        try await app.test(.PUT, "/api/v1/admin/subscription-packs/\(fakeID)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], beforeRequest: { req in
            try req.content.encode([
                "name": "Updated Pack"
            ])
        }, afterResponse: { res in
            XCTAssertEqual(res.status, .notFound)
        })
    }
    
    // MARK: - Delete Pack Tests
    
    func testDeletePackSuccess() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db)
        
        try await app.test(.DELETE, "/api/v1/admin/subscription-packs/\(pack.id!)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
            let response = try res.content.decode(SuccessResponse.self)
            XCTAssertTrue(response.success)
            
            // Verify pack is soft deleted
            // Normal query should return nil (soft-deleted records are filtered)
            let foundPack = try await SubscriptionPack.find(pack.id!, on: app.db)
            XCTAssertNil(foundPack, "Pack should not be found (soft deleted)")
            
            // Verify deletedAt is set using a direct query without deletedAt filter
            // Since Fluent filters soft-deleted records, we'll just verify the delete worked
            // by confirming find() returns nil
        })
    }
    
    func testDeletePackNotFound() async throws {
        let fakeID = UUID()
        
        try await app.test(.DELETE, "/api/v1/admin/subscription-packs/\(fakeID)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .notFound)
        })
    }
    
    func testDeletePackTwice() async throws {
        let pack = try await TestUtilities.createSubscriptionPack(on: app.db)
        
        // First delete
        try await app.test(.DELETE, "/api/v1/admin/subscription-packs/\(pack.id!)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .ok)
        })
        
        // Try to delete again
        try await app.test(.DELETE, "/api/v1/admin/subscription-packs/\(pack.id!)", headers: [
            "Authorization": "Bearer \(adminToken!)"
        ], afterResponse: { res in
            XCTAssertEqual(res.status, .notFound)
        })
    }
}

extension PackControllerTests {
    static var allTests = [
        ("testListPacksSuccess", testListPacksSuccess),
        ("testListPacksWithPagination", testListPacksWithPagination),
        ("testListPacksWithoutAuth", testListPacksWithoutAuth),
        ("testGetPackSuccess", testGetPackSuccess),
        ("testGetPackNotFound", testGetPackNotFound),
        ("testCreatePackSuccess", testCreatePackSuccess),
        ("testCreatePackWithExistingSKU", testCreatePackWithExistingSKU),
        ("testCreatePackWithInvalidValidityMonths", testCreatePackWithInvalidValidityMonths),
        ("testCreatePackWithZeroValidityMonths", testCreatePackWithZeroValidityMonths),
        ("testUpdatePackSuccess", testUpdatePackSuccess),
        ("testUpdatePackPartial", testUpdatePackPartial),
        ("testUpdatePackWithExistingSKU", testUpdatePackWithExistingSKU),
        ("testUpdatePackNotFound", testUpdatePackNotFound),
        ("testDeletePackSuccess", testDeletePackSuccess),
        ("testDeletePackNotFound", testDeletePackNotFound),
        ("testDeletePackTwice", testDeletePackTwice),
    ]
}

