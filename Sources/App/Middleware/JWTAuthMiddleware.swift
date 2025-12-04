import Vapor
import JWT
import JWTKit

struct JWTAuthMiddleware: AsyncMiddleware {
    func respond(to request: Request, chainingTo next: AsyncResponder) async throws -> Response {
        guard let authHeader = request.headers.bearerAuthorization else {
            throw Abort(.unauthorized, reason: "Missing authorization header")
        }
        
        do {
            let payload = try request.jwt.verify(authHeader.token, as: JWTPayload.self)
            request.auth.login(payload)
        } catch {
            throw Abort(.unauthorized, reason: "Invalid token")
        }
        
        return try await next.respond(to: request)
    }
}

struct JWTPayload: Authenticatable, JWTKit.JWTPayload {
    let id: UUID
    let email: String
    let role: String
    let exp: ExpirationClaim
    
    init(id: UUID, email: String, role: String, expirationTime: TimeInterval = 3600) {
        self.id = id
        self.email = email
        self.role = role
        self.exp = ExpirationClaim(value: Date().addingTimeInterval(expirationTime))
    }
    
    func verify(using signer: JWTSigner) throws {
        try exp.verifyNotExpired()
    }
}

