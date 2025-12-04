import Vapor
import Fluent

struct APIKeyMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: AsyncResponder) async throws -> Response {
        guard let apiKey = request.headers.first(name: "X-API-Key") else {
            throw Abort(.unauthorized, reason: "Missing API key")
        }
        
        guard let user = try await User.query(on: request.db)
            .filter(\.$apiKey == apiKey)
            .first() else {
            throw Abort(.unauthorized, reason: "Invalid API key")
        }
        
        guard user.role == .customer else {
            throw Abort(.forbidden, reason: "API key authentication is only for customers")
        }
        
        // Attach user to request
        request.auth.login(user)
        
        return try await next.respond(to: request)
    }
}

