import Vapor
import Fluent

struct CustomerController {
    
    // List customers (Admin only)
    static func list(req: Request) async throws -> PaginatedResponse<CustomerResponse> {
        let page = req.query[Int.self, at: "page"] ?? 1
        let limit = min(req.query[Int.self, at: "limit"] ?? 10, 100)
        let search = req.query[String.self, at: "search"]
        
        var query = Customer.query(on: req.db)
            .with(\.$user)
            .filter(\.$deletedAt == nil)
        
        if let search = search, !search.isEmpty {
            query = query.group(.or) { group in
                group.filter(\.$name ~~ search)
                group.filter(\.$phone ~~ search)
            }
        }
        
        let total = try await query.count()
        let customers = try await query
            .sort(\.$createdAt, .descending)
            .offset((page - 1) * limit)
            .limit(limit)
            .all()
        
        let customerResponses = try await customers.asyncMap { customer in
            try await CustomerResponse(from: customer, on: req.db)
        }
        
        return PaginatedResponse(
            success: true,
            data: customerResponses,
            pagination: PaginationInfo(page: page, limit: limit, total: total)
        )
    }
    
    // Get customer by ID
    static func get(req: Request) async throws -> CustomerDetailResponse {
        guard let customerID = req.parameters.get("customer_id", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid customer ID")
        }
        
        guard let customer = try await Customer.query(on: req.db)
            .filter(\.$id == customerID)
            .filter(\.$deletedAt == nil)
            .with(\.$user)
            .first() else {
            throw Abort(.notFound, reason: "Customer not found")
        }
        
        return try await CustomerDetailResponse(
            success: true,
            customer: CustomerResponse(from: customer, on: req.db)
        )
    }
    
    // Create customer (Admin only)
    static func create(req: Request) async throws -> CustomerDetailResponse {
        let createRequest = try req.content.decode(CustomerCreateRequest.self)
        
        // Check if email already exists
        if let existingUser = try await User.query(on: req.db)
            .filter(\.$email == createRequest.email)
            .first() {
            throw Abort(.badRequest, reason: "Email already registered")
        }
        
        // Create user with random password (admin will set it separately)
        let tempPassword = UUID().uuidString
        let user = try User.create(from: createRequest.email, password: tempPassword, role: .customer)
        try await user.save(on: req.db)
        
        // Create customer
        let customer = Customer(userID: user.id!, name: createRequest.name, phone: createRequest.phone)
        try await customer.save(on: req.db)
        
        return try await CustomerDetailResponse(
            success: true,
            customer: CustomerResponse(from: customer, on: req.db)
        )
    }
    
    // Update customer
    static func update(req: Request) async throws -> CustomerDetailResponse {
        guard let customerID = req.parameters.get("customer_id", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid customer ID")
        }
        
        guard let customer = try await Customer.query(on: req.db)
            .filter(\.$id == customerID)
            .filter(\.$deletedAt == nil)
            .with(\.$user)
            .first() else {
            throw Abort(.notFound, reason: "Customer not found")
        }
        
        let updateRequest = try req.content.decode(CustomerUpdateRequest.self)
        
        if let name = updateRequest.name {
            customer.name = name
        }
        if let phone = updateRequest.phone {
            customer.phone = phone
        }
        
        try await customer.save(on: req.db)
        
        return try await CustomerDetailResponse(
            success: true,
            customer: CustomerResponse(from: customer, on: req.db)
        )
    }
    
    // Soft delete customer
    static func delete(req: Request) async throws -> SuccessResponse {
        guard let customerID = req.parameters.get("customer_id", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid customer ID")
        }
        
        guard let customer = try await Customer.query(on: req.db)
            .filter(\.$id == customerID)
            .filter(\.$deletedAt == nil)
            .first() else {
            throw Abort(.notFound, reason: "Customer not found")
        }
        
        try await customer.delete(on: req.db)
        
        return SuccessResponse(success: true, message: "Customer deleted successfully")
    }
}

// DTOs for Customer
struct CustomerCreateRequest: Content {
    let name: String
    let email: String
    let phone: String
}

struct CustomerUpdateRequest: Content {
    let name: String?
    let phone: String?
}

struct CustomerResponse: Content {
    let id: UUID
    let name: String
    let email: String
    let phone: String?
    let createdAt: Date?
    let updatedAt: Date?
    
    init(from customer: Customer, on db: Database) async throws {
        self.id = customer.id!
        self.name = customer.name
        self.phone = customer.phone
        
        let user = try await customer.$user.get(on: db)
        self.email = user.email
        self.createdAt = customer.createdAt
        self.updatedAt = customer.updatedAt
    }
}

struct CustomerDetailResponse: Content {
    let success: Bool
    let customer: CustomerResponse
}

