import Vapor

struct ErrorResponse: Content {
    let success: Bool
    let message: String
}

struct SuccessResponse: Content {
    let success: Bool
    let message: String
}

struct PaginationInfo: Content {
    let page: Int
    let limit: Int
    let total: Int
}

struct PaginatedResponse<T: Content>: Content {
    let success: Bool
    let data: [T]
    let pagination: PaginationInfo
}

struct RootResponse: Content {
    let name: String
    let version: String
    let status: String
    let endpoints: EndpointsInfo
}

struct EndpointsInfo: Content {
    let authentication: String
    let admin: String
    let customer: String
    let sdk: String
}

