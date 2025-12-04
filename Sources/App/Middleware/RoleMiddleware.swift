import Vapor

struct AdminMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: AsyncResponder) async throws -> Response {
        guard let payload = request.auth.get(JWTPayload.self) else {
            throw Abort(.unauthorized, reason: "Authentication required")
        }
        
        guard payload.role == "admin" else {
            throw Abort(.forbidden, reason: "Admin access required")
        }
        
        return try await next.respond(to: request)
    }
}

struct CustomerMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: AsyncResponder) async throws -> Response {
        guard let payload = request.auth.get(JWTPayload.self) else {
            throw Abort(.unauthorized, reason: "Authentication required")
        }
        
        guard payload.role == "customer" else {
            throw Abort(.forbidden, reason: "Customer access required")
        }
        
        return try await next.respond(to: request)
    }
}

