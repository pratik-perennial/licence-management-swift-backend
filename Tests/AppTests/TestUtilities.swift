import XCTVapor
import Vapor
import Fluent
import FluentSQLiteDriver
import JWT
@testable import App

final class TestUtilities {
    
    static func createTestApp() throws -> Application {
        let app = Application(.testing)
        
        // Use in-memory SQLite for tests
        app.databases.use(.sqlite(.memory), as: .sqlite)
        
        // Configure JWT
        app.jwt.signers.use(.hs256(key: "test-secret-key"))
        
        // Register migrations
        app.migrations.add(CreateTables())
        
        // Register routes
        try routes(app)
        
        // Run migrations
        try app.autoMigrate().wait()
        
        return app
    }
    
    static func createAdminUser(on db: Database, email: String = "admin@test.com", password: String = "admin123") async throws -> User {
        let user = try User.create(from: email, password: password, role: .admin)
        try await user.save(on: db)
        return user
    }
    
    static func createCustomerUser(on db: Database, email: String = "customer@test.com", password: String = "customer123", name: String = "Test Customer", phone: String? = "1234567890") async throws -> (User, Customer) {
        let user = try User.create(from: email, password: password, role: .customer)
        try await user.save(on: db)
        
        let customer = Customer(userID: user.id!, name: name, phone: phone)
        try await customer.save(on: db)
        
        return (user, customer)
    }
    
    static func createSubscriptionPack(on db: Database, name: String = "Test Pack", sku: String = "TEST-SKU-001", price: Double = 99.99, validityMonths: Int = 1) async throws -> SubscriptionPack {
        let pack = SubscriptionPack(
            name: name,
            description: "Test description",
            sku: sku,
            price: price,
            validityMonths: validityMonths
        )
        try await pack.save(on: db)
        return pack
    }
    
    static func createSubscription(on db: Database, customerID: UUID, packID: UUID, status: SubscriptionStatus) async throws -> Subscription {
        let subscription = Subscription(
            customerID: customerID,
            packID: packID,
            status: status
        )
        
        if status == .active {
            subscription.assignedAt = Date()
            let pack = try await SubscriptionPack.find(packID, on: db)
            if let pack = pack {
                subscription.expiresAt = Calendar.current.date(byAdding: .month, value: pack.validityMonths, to: Date())
            }
        }
        
        try await subscription.save(on: db)
        return subscription
    }
    
    static func generateJWTToken(for user: User, on app: Application) throws -> String {
        let payload = JWTPayload(id: user.id!, email: user.email, role: user.role.rawValue)
        return try app.jwt.signers.sign(payload)
    }
}

