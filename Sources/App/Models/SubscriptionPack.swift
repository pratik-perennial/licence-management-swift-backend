import Fluent
import Vapor

final class SubscriptionPack: Model, Content {
    static let schema = "subscription_packs"
    
    @ID(key: .id)
    var id: UUID?
    
    @Field(key: "name")
    var name: String
    
    @Field(key: "description")
    var description: String?
    
    @Field(key: "sku")
    var sku: String
    
    @Field(key: "price")
    var price: Double
    
    @Field(key: "validity_months")
    var validityMonths: Int
    
    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?
    
    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?
    
    @Timestamp(key: "deleted_at", on: .delete)
    var deletedAt: Date?
    
    @Children(for: \.$pack)
    var subscriptions: [Subscription]
    
    init() {}
    
    init(id: UUID? = nil, name: String, description: String?, sku: String, price: Double, validityMonths: Int) {
        self.id = id
        self.name = name
        self.description = description
        self.sku = sku
        self.price = price
        self.validityMonths = validityMonths
    }
}

extension SubscriptionPack {
    var isDeleted: Bool {
        return deletedAt != nil
    }
}

