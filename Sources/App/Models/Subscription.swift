import Fluent
import Vapor

final class Subscription: Model, Content {
    static let schema = "subscriptions"
    
    @ID(key: .id)
    var id: UUID?
    
    @Parent(key: "customer_id")
    var customer: Customer
    
    @Parent(key: "pack_id")
    var pack: SubscriptionPack
    
    @Field(key: "status")
    var status: SubscriptionStatus
    
    @Timestamp(key: "requested_at", on: .create)
    var requestedAt: Date?
    
    @Timestamp(key: "approved_at", on: .update)
    var approvedAt: Date?
    
    @Timestamp(key: "assigned_at", on: .update)
    var assignedAt: Date?
    
    @Field(key: "expires_at")
    var expiresAt: Date?
    
    @Timestamp(key: "deactivated_at", on: .update)
    var deactivatedAt: Date?
    
    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?
    
    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?
    
    init() {}
    
    init(id: UUID? = nil, customerID: Customer.IDValue, packID: SubscriptionPack.IDValue, status: SubscriptionStatus) {
        self.id = id
        self.$customer.id = customerID
        self.$pack.id = packID
        self.status = status
    }
}

enum SubscriptionStatus: String, Codable, CaseIterable {
    case requested
    case approved
    case active
    case inactive
    case expired
}

extension Subscription {
    var isValid: Bool {
        guard status == .active else { return false }
        guard let expiresAt = expiresAt else { return false }
        return expiresAt > Date()
    }
}

