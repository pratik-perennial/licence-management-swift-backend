import Fluent
import Vapor

final class Customer: Model, Content {
    static let schema = "customers"
    
    @ID(key: .id)
    var id: UUID?
    
    @Parent(key: "user_id")
    var user: User
    
    @Field(key: "name")
    var name: String
    
    @Field(key: "phone")
    var phone: String?
    
    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?
    
    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?
    
    @Timestamp(key: "deleted_at", on: .delete)
    var deletedAt: Date?
    
    @Children(for: \.$customer)
    var subscriptions: [Subscription]
    
    init() {}
    
    init(id: UUID? = nil, userID: User.IDValue, name: String, phone: String? = nil) {
        self.id = id
        self.$user.id = userID
        self.name = name
        self.phone = phone
    }
}

extension Customer {
    var isDeleted: Bool {
        return deletedAt != nil
    }
}

