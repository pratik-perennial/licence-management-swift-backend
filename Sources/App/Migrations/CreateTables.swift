import Fluent
import Vapor

struct CreateTables: Migration {
    func prepare(on database: Database) -> EventLoopFuture<Void> {
        return database.schema("users")
            .id()
            .field("email", .string, .required)
            .unique(on: "email")
            .field("password_hash", .string, .required)
            .field("role", .string, .required)
            .field("api_key", .string)
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .create()
            .flatMap { _ in
                database.schema("customers")
                    .id()
                    .field("user_id", .uuid, .required, .references("users", "id", onDelete: .cascade))
                    .unique(on: "user_id")
                    .field("name", .string, .required)
                    .field("phone", .string)
                    .field("created_at", .datetime)
                    .field("updated_at", .datetime)
                    .field("deleted_at", .datetime)
                    .create()
            }
            .flatMap { _ in
                database.schema("subscription_packs")
                    .id()
                    .field("name", .string, .required)
                    .field("description", .string)
                    .field("sku", .string, .required)
                    .unique(on: "sku")
                    .field("price", .double, .required)
                    .field("validity_months", .int, .required)
                    .field("created_at", .datetime)
                    .field("updated_at", .datetime)
                    .field("deleted_at", .datetime)
                    .create()
            }
            .flatMap { _ in
                database.schema("subscriptions")
                    .id()
                    .field("customer_id", .uuid, .required, .references("customers", "id", onDelete: .cascade))
                    .field("pack_id", .uuid, .required, .references("subscription_packs", "id", onDelete: .cascade))
                    .field("status", .string, .required)
                    .field("requested_at", .datetime)
                    .field("approved_at", .datetime)
                    .field("assigned_at", .datetime)
                    .field("expires_at", .datetime)
                    .field("deactivated_at", .datetime)
                    .field("created_at", .datetime)
                    .field("updated_at", .datetime)
                    .create()
            }
            // Note: Indexes are automatically created for unique fields
            // Additional indexes can be added here if needed
    }
    
    func revert(on database: Database) -> EventLoopFuture<Void> {
        return database.schema("subscriptions").delete()
            .flatMap { _ in database.schema("subscription_packs").delete() }
            .flatMap { _ in database.schema("customers").delete() }
            .flatMap { _ in database.schema("users").delete() }
    }
}

struct SeedAdminUser: Migration {
    func prepare(on database: Database) -> EventLoopFuture<Void> {
        let adminEmail = Environment.get("ADMIN_EMAIL") ?? "admin@example.com"
        let adminPassword = Environment.get("ADMIN_PASSWORD") ?? "admin123"
        
        return User.query(on: database)
            .filter(\.$email == adminEmail)
            .first()
            .flatMap { existingUser in
                if existingUser != nil {
                    return database.eventLoop.makeSucceededFuture(())
                }
                
                do {
                    let adminUser = try User.create(from: adminEmail, password: adminPassword, role: .admin)
                    return adminUser.save(on: database)
                } catch {
                    return database.eventLoop.makeFailedFuture(error)
                }
            }
    }
    
    func revert(on database: Database) -> EventLoopFuture<Void> {
        return database.eventLoop.makeSucceededFuture(())
    }
}

