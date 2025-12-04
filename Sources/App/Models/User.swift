import Fluent
import Vapor
import BCrypt

final class User: Model, Content {
    static let schema = "users"
    
    @ID(key: .id)
    var id: UUID?
    
    @Field(key: "email")
    var email: String
    
    @Field(key: "password_hash")
    var passwordHash: String
    
    @Field(key: "role")
    var role: UserRole
    
    @Field(key: "api_key")
    var apiKey: String?
    
    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?
    
    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?
    
    @Children(for: \.$user)
    var customers: [Customer]
    
    init() {}
    
    init(id: UUID? = nil, email: String, passwordHash: String, role: UserRole, apiKey: String? = nil) {
        self.id = id
        self.email = email
        self.passwordHash = passwordHash
        self.role = role
        self.apiKey = apiKey
    }
    
    func verify(password: String) throws -> Bool {
        return try BCryptDigest().verify(password, created: self.passwordHash)
    }
    
    static func create(from email: String, password: String, role: UserRole) throws -> User {
        let hashedPassword = try BCryptDigest().hash(password)
        return User(email: email, passwordHash: hashedPassword, role: role)
    }
}

enum UserRole: String, Codable, CaseIterable {
    case admin
    case customer
}

extension User: Authenticatable {}

