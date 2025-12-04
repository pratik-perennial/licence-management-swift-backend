import Vapor
import Fluent

struct PackController {
    
    // List subscription packs
    static func list(req: Request) async throws -> PaginatedResponse<SubscriptionPackResponse> {
        let page = req.query[Int.self, at: "page"] ?? 1
        let limit = min(req.query[Int.self, at: "limit"] ?? 10, 100)
        
        let total = try await SubscriptionPack.query(on: req.db)
            .filter(\.$deletedAt == nil)
            .count()
        
        let packs = try await SubscriptionPack.query(on: req.db)
            .filter(\.$deletedAt == nil)
            .sort(\.$createdAt, .descending)
            .offset((page - 1) * limit)
            .limit(limit)
            .all()
        
        let packResponses = packs.map { SubscriptionPackResponse(from: $0) }
        
        return PaginatedResponse(
            success: true,
            data: packResponses,
            pagination: PaginationInfo(page: page, limit: limit, total: total)
        )
    }
    
    // Get pack by ID
    static func get(req: Request) async throws -> PackDetailResponse {
        guard let packID = req.parameters.get("pack_id", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid pack ID")
        }
        
        guard let pack = try await SubscriptionPack.query(on: req.db)
            .filter(\.$id == packID)
            .filter(\.$deletedAt == nil)
            .first() else {
            throw Abort(.notFound, reason: "Subscription pack not found")
        }
        
        return PackDetailResponse(
            success: true,
            pack: SubscriptionPackResponse(from: pack)
        )
    }
    
    // Create subscription pack
    static func create(req: Request) async throws -> PackDetailResponse {
        let createRequest = try req.content.decode(SubscriptionPackCreateRequest.self)
        
        // Validate validity_months
        guard createRequest.validityMonths >= 1 && createRequest.validityMonths <= 12 else {
            throw Abort(.badRequest, reason: "Validity months must be between 1 and 12")
        }
        
        // Check if SKU already exists
        if let existingPack = try await SubscriptionPack.query(on: req.db)
            .filter(\.$sku == createRequest.sku)
            .filter(\.$deletedAt == nil)
            .first() {
            throw Abort(.badRequest, reason: "SKU already exists")
        }
        
        let pack = SubscriptionPack(
            name: createRequest.name,
            description: createRequest.description,
            sku: createRequest.sku,
            price: createRequest.price,
            validityMonths: createRequest.validityMonths
        )
        
        try await pack.save(on: req.db)
        
        return PackDetailResponse(
            success: true,
            pack: SubscriptionPackResponse(from: pack)
        )
    }
    
    // Update subscription pack
    static func update(req: Request) async throws -> PackDetailResponse {
        guard let packID = req.parameters.get("pack_id", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid pack ID")
        }
        
        guard let pack = try await SubscriptionPack.query(on: req.db)
            .filter(\.$id == packID)
            .filter(\.$deletedAt == nil)
            .first() else {
            throw Abort(.notFound, reason: "Subscription pack not found")
        }
        
        let updateRequest = try req.content.decode(SubscriptionPackUpdateRequest.self)
        
        if let name = updateRequest.name {
            pack.name = name
        }
        if let description = updateRequest.description {
            pack.description = description
        }
        if let sku = updateRequest.sku {
            // Check if SKU already exists (excluding current pack)
            if let existingPack = try await SubscriptionPack.query(on: req.db)
                .filter(\.$sku == sku)
                .filter(\.$id != packID)
                .filter(\.$deletedAt == nil)
                .first() {
                throw Abort(.badRequest, reason: "SKU already exists")
            }
            pack.sku = sku
        }
        if let price = updateRequest.price {
            pack.price = price
        }
        if let validityMonths = updateRequest.validityMonths {
            guard validityMonths >= 1 && validityMonths <= 12 else {
                throw Abort(.badRequest, reason: "Validity months must be between 1 and 12")
            }
            pack.validityMonths = validityMonths
        }
        
        try await pack.save(on: req.db)
        
        return PackDetailResponse(
            success: true,
            pack: SubscriptionPackResponse(from: pack)
        )
    }
    
    // Soft delete subscription pack
    static func delete(req: Request) async throws -> SuccessResponse {
        guard let packID = req.parameters.get("pack_id", as: UUID.self) else {
            throw Abort(.badRequest, reason: "Invalid pack ID")
        }
        
        guard let pack = try await SubscriptionPack.query(on: req.db)
            .filter(\.$id == packID)
            .filter(\.$deletedAt == nil)
            .first() else {
            throw Abort(.notFound, reason: "Subscription pack not found")
        }
        
        try await pack.delete(on: req.db)
        
        return SuccessResponse(success: true, message: "Subscription pack deleted successfully")
    }
}

// DTOs for Subscription Pack
struct SubscriptionPackCreateRequest: Content {
    let name: String
    let description: String?
    let sku: String
    let price: Double
    let validityMonths: Int
    
    enum CodingKeys: String, CodingKey {
        case name
        case description
        case sku
        case price
        case validityMonths = "validity_months"
    }
}

struct SubscriptionPackUpdateRequest: Content {
    let name: String?
    let description: String?
    let sku: String?
    let price: Double?
    let validityMonths: Int?
    
    enum CodingKeys: String, CodingKey {
        case name
        case description
        case sku
        case price
        case validityMonths = "validity_months"
    }
}

struct SubscriptionPackResponse: Content {
    let id: UUID
    let name: String
    let description: String?
    let sku: String
    let price: Double
    let validityMonths: Int
    let createdAt: Date?
    let updatedAt: Date?
    
    init(from pack: SubscriptionPack) {
        self.id = pack.id!
        self.name = pack.name
        self.description = pack.description
        self.sku = pack.sku
        self.price = pack.price
        self.validityMonths = pack.validityMonths
        self.createdAt = pack.createdAt
        self.updatedAt = pack.updatedAt
    }
}

struct PackDetailResponse: Content {
    let success: Bool
    let pack: SubscriptionPackResponse
}

