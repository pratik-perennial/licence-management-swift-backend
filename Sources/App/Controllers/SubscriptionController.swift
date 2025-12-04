import Vapor
import Fluent

struct SubscriptionController {
    
    // List all subscriptions (Admin)
    static func list(req: Request) async throws -> PaginatedResponse<SubscriptionResponse> {
        let page = req.query[Int.self, at: "page"] ?? 1
        let limit = min(req.query[Int.self, at: "limit"] ?? 10, 100)
        let statusFilter = req.query[String.self, at: "status"]
        
        var query = Subscription.query(on: req.db)
            .with(\.$customer) { customer in
                customer.with(\.$user)
            }
            .with(\.$pack)
        
        if let statusFilter = statusFilter,
           let status = SubscriptionStatus(rawValue: statusFilter) {
            query = query.filter(\.$status == status)
        }
        
        let total = try await query.count()
        let subscriptions = try await query
            .sort(\.$createdAt, .descending)
            .offset((page - 1) * limit)
            .limit(limit)
            .all()
        
        let subscriptionResponses = try await subscriptions.asyncMap { subscription in
            try await SubscriptionResponse(from: subscription, on: req.db)
        }
        
        return PaginatedResponse(
            success: true,
            data: subscriptionResponses,
            pagination: PaginationInfo(page: page, limit: limit, total: total)
        )
    }
    
    // Approve subscription request (Admin)
    static func approve(req: Request) async throws -> SuccessResponse {
        guard let subscriptionID = req.parameters.get("subscription_id", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid subscription ID")
        }
        
        guard let subscription = try await Subscription.query(on: req.db)
            .filter(\.$id == subscriptionID)
            .with(\.$pack)
            .first() else {
            throw Abort(.notFound, reason: "Subscription not found")
        }
        
        guard subscription.status == .requested else {
            throw Abort(.badRequest, reason: "Only requested subscriptions can be approved")
        }
        
        subscription.status = .approved
        subscription.approvedAt = Date()
        try await subscription.save(on: req.db)
        
        return SuccessResponse(success: true, message: "Subscription approved successfully")
    }
    
    // Assign subscription to customer (Admin)
    static func assign(req: Request) async throws -> SuccessResponse {
        guard let customerID = req.parameters.get("customer_id", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid customer ID")
        }
        
        let assignRequest = try req.content.decode(AssignSubscriptionRequest.self)
        
        guard let customer = try await Customer.query(on: req.db)
            .filter(\.$id == customerID)
            .filter(\.$deletedAt == nil)
            .first() else {
            throw Abort(.notFound, reason: "Customer not found")
        }
        
        guard let pack = try await SubscriptionPack.query(on: req.db)
            .filter(\.$id == assignRequest.packId)
            .filter(\.$deletedAt == nil)
            .first() else {
            throw Abort(.notFound, reason: "Subscription pack not found")
        }
        
        // Check for active subscription
        let activeSubscription = try await Subscription.query(on: req.db)
            .filter(\.$customer.$id == customerID)
            .filter(\.$status == .active)
            .first()
        
        if activeSubscription != nil {
            throw Abort(.badRequest, reason: "Customer already has an active subscription")
        }
        
        // Create and activate subscription
        let subscription = Subscription(
            customerID: customerID,
            packID: assignRequest.packId,
            status: .active
        )
        
        subscription.assignedAt = Date()
        let calendar = Calendar.current
        subscription.expiresAt = calendar.date(byAdding: .month, value: pack.validityMonths, to: Date())
        
        try await subscription.save(on: req.db)
        
        return SuccessResponse(success: true, message: "Subscription assigned successfully")
    }
    
    // Unassign subscription (Admin)
    static func unassign(req: Request) async throws -> SuccessResponse {
        guard let customerID = req.parameters.get("customer_id", as: UUID.self),
              let subscriptionID = req.parameters.get("subscription_id", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid parameters")
        }
        
        guard let subscription = try await Subscription.query(on: req.db)
            .filter(\.$id == subscriptionID)
            .filter(\.$customer.$id == customerID)
            .first() else {
            throw Abort(.notFound, reason: "Subscription not found")
        }
        
        subscription.status = .inactive
        subscription.deactivatedAt = Date()
        try await subscription.save(on: req.db)
        
        return SuccessResponse(success: true, message: "Subscription unassigned successfully")
    }
    
    // Get customer's current subscription
    static func getCurrent(req: Request) async throws -> CustomerSubscriptionResponse {
        let user = try await getUserFromRequest(req)
        let customer = try await getCustomerFromUser(user, on: req.db)
        
        guard let subscription = try await Subscription.query(on: req.db)
            .filter(\.$customer.$id == customer.id!)
            .filter(\.$status == .active)
            .with(\.$pack)
            .first() else {
            throw Abort(.notFound, reason: "No active subscription found")
        }
        
        return try await CustomerSubscriptionResponse(
            success: true,
            subscription: SubscriptionDetailResponse(from: subscription, on: req.db)
        )
    }
    
    // Request new subscription (Customer)
    static func request(req: Request) async throws -> SubscriptionCreateResponse {
        let user = try await getUserFromRequest(req)
        let customer = try await getCustomerFromUser(user, on: req.db)
        
        let requestData = try req.content.decode(SubscriptionRequest.self)
        
        return try await createSubscriptionRequest(customer: customer, sku: requestData.sku, on: req.db)
    }
    
    // Request new subscription (SDK)
    static func sdkRequest(req: Request) async throws -> SubscriptionCreateResponse {
        let user = try req.auth.require(User.self)
        let customer = try await getCustomerFromUser(user, on: req.db)
        
        let requestData = try req.content.decode(SDKSubscriptionRequest.self)
        
        return try await createSubscriptionRequest(customer: customer, sku: requestData.packSku, on: req.db)
    }
    
    // Helper method to create subscription request
    private static func createSubscriptionRequest(customer: Customer, sku: String, on db: Database) async throws -> SubscriptionCreateResponse {
        // Check for active subscription
        let activeSubscription = try await Subscription.query(on: db)
            .filter(\.$customer.$id == customer.id!)
            .filter(\.$status == .active)
            .first()
        
        if activeSubscription != nil {
            throw Abort(.badRequest, reason: "Customer already has an active subscription")
        }
        
        // Find pack by SKU
        guard let pack = try await SubscriptionPack.query(on: db)
            .filter(\.$sku == sku)
            .filter(\.$deletedAt == nil)
            .first() else {
            throw Abort(.notFound, reason: "Subscription pack not found")
        }
        
        // Create subscription request
        let subscription = Subscription(
            customerID: customer.id!,
            packID: pack.id!,
            status: .requested
        )
        
        try await subscription.save(on: db)
        
        return SubscriptionCreateResponse(
            success: true,
            message: "Subscription request submitted successfully",
            subscription: SubscriptionRequestResponse(from: subscription)
        )
    }
    
    // Deactivate subscription (Customer)
    static func deactivate(req: Request) async throws -> DeactivateResponse {
        let user = try await getUserFromRequest(req)
        let customer = try await getCustomerFromUser(user, on: req.db)
        
        guard let subscription = try await Subscription.query(on: req.db)
            .filter(\.$customer.$id == customer.id!)
            .filter(\.$status == .active)
            .first() else {
            throw Abort(.notFound, reason: "No active subscription found")
        }
        
        subscription.status = .inactive
        subscription.deactivatedAt = Date()
        try await subscription.save(on: req.db)
        
        return DeactivateResponse(
            success: true,
            message: "Subscription deactivated successfully",
            deactivatedAt: subscription.deactivatedAt
        )
    }
    
    // Get subscription history
    static func history(req: Request) async throws -> SubscriptionHistoryResponse {
        let user = try await getUserFromRequest(req)
        let customer = try await getCustomerFromUser(user, on: req.db)
        
        let page = req.query[Int.self, at: "page"] ?? 1
        let limit = min(req.query[Int.self, at: "limit"] ?? 10, 100)
        let sort = req.query[String.self, at: "sort"] ?? "desc"
        
        let total = try await Subscription.query(on: req.db)
            .filter(\.$customer.$id == customer.id!)
            .count()
        
        var query = Subscription.query(on: req.db)
            .filter(\.$customer.$id == customer.id!)
            .with(\.$pack)
        
        if sort == "asc" {
            query = query.sort(\.$createdAt, .ascending)
        } else {
            query = query.sort(\.$createdAt, .descending)
        }
        
        let subscriptions = try await query
            .offset((page - 1) * limit)
            .limit(limit)
            .all()
        
        let historyItems = try await subscriptions.asyncMap { subscription in
            try await SubscriptionHistoryItem(from: subscription, on: req.db)
        }
        
        return SubscriptionHistoryResponse(
            success: true,
            history: historyItems,
            pagination: PaginationInfo(page: page, limit: limit, total: total)
        )
    }
    
    // Helper methods
    private static func getUserFromRequest(_ req: Request) async throws -> User {
        if let payload = req.auth.get(JWTPayload.self) {
            guard let user = try await User.query(on: req.db)
                .filter(\.$id == payload.id)
                .first() else {
                throw Abort(.unauthorized, reason: "User not found")
            }
            return user
        } else if let user = req.auth.get(User.self) {
            return user
        } else {
            throw Abort(.unauthorized, reason: "Authentication required")
        }
    }
    
    private static func getCustomerFromUser(_ user: User, on db: Database) async throws -> Customer {
        guard let customer = try await Customer.query(on: db)
            .filter(\.$user.$id == user.id!)
            .first() else {
            throw Abort(.notFound, reason: "Customer profile not found")
        }
        return customer
    }
}

// DTOs for Subscription
struct SubscriptionRequest: Content {
    let sku: String
}

struct SDKSubscriptionRequest: Content {
    let packSku: String
    
    enum CodingKeys: String, CodingKey {
        case packSku = "pack_sku"
    }
}

struct AssignSubscriptionRequest: Content {
    let packId: UUID
}

struct SubscriptionResponse: Content {
    let id: UUID
    let customerId: UUID
    let packId: UUID
    let status: String
    let packName: String
    let packSku: String
    let price: Double
    let validityMonths: Int
    let requestedAt: Date?
    let approvedAt: Date?
    let assignedAt: Date?
    let expiresAt: Date?
    let deactivatedAt: Date?
    let createdAt: Date?
    let updatedAt: Date?
    
    init(from subscription: Subscription, on db: Database) async throws {
        self.id = subscription.id!
        self.customerId = subscription.$customer.id
        self.packId = subscription.$pack.id
        self.status = subscription.status.rawValue
        self.requestedAt = subscription.requestedAt
        self.approvedAt = subscription.approvedAt
        self.assignedAt = subscription.assignedAt
        self.expiresAt = subscription.expiresAt
        self.deactivatedAt = subscription.deactivatedAt
        self.createdAt = subscription.createdAt
        self.updatedAt = subscription.updatedAt
        
        let pack = try await subscription.$pack.get(on: db)
        self.packName = pack.name
        self.packSku = pack.sku
        self.price = pack.price
        self.validityMonths = pack.validityMonths
    }
}

struct SubscriptionDetailResponse: Content {
    let id: UUID
    let pack: PackInfo
    let status: String
    let assignedAt: Date?
    let expiresAt: Date?
    let isValid: Bool
    
    init(from subscription: Subscription, on db: Database) async throws {
        self.id = subscription.id!
        self.status = subscription.status.rawValue
        self.assignedAt = subscription.assignedAt
        self.expiresAt = subscription.expiresAt
        self.isValid = subscription.isValid
        
        let pack = try await subscription.$pack.get(on: db)
        self.pack = PackInfo(from: pack)
    }
}

struct PackInfo: Content {
    let name: String
    let sku: String
    let price: Double
    let validityMonths: Int
    
    init(from pack: SubscriptionPack) {
        self.name = pack.name
        self.sku = pack.sku
        self.price = pack.price
        self.validityMonths = pack.validityMonths
    }
}

struct SubscriptionRequestResponse: Content {
    let id: UUID
    let status: String
    let requestedAt: Date?
    
    init(from subscription: Subscription) {
        self.id = subscription.id!
        self.status = subscription.status.rawValue
        self.requestedAt = subscription.requestedAt
    }
}

struct SubscriptionCreateResponse: Content {
    let success: Bool
    let message: String
    let subscription: SubscriptionRequestResponse
}

struct CustomerSubscriptionResponse: Content {
    let success: Bool
    let subscription: SubscriptionDetailResponse
}

struct DeactivateResponse: Content {
    let success: Bool
    let message: String
    let deactivatedAt: Date?
}

struct SubscriptionHistoryItem: Content {
    let id: UUID
    let packName: String
    let status: String
    let assignedAt: Date?
    let expiresAt: Date?
    
    init(from subscription: Subscription, on db: Database) async throws {
        self.id = subscription.id!
        self.status = subscription.status.rawValue
        self.assignedAt = subscription.assignedAt
        self.expiresAt = subscription.expiresAt
        
        let pack = try await subscription.$pack.get(on: db)
        self.packName = pack.name
    }
}

struct SubscriptionHistoryResponse: Content {
    let success: Bool
    let history: [SubscriptionHistoryItem]
    let pagination: PaginationInfo
}

