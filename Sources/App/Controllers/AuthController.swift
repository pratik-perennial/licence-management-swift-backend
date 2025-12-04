import Vapor
import JWT
import Fluent

struct AuthController {
    
    // Admin Login
    static func adminLogin(req: Request) async throws -> LoginResponse {
        let loginRequest = try req.content.decode(AdminLoginRequest.self)
        
        guard let user = try await User.query(on: req.db)
            .filter(\.$email == loginRequest.email)
            .first() else {
            throw Abort(.unauthorized, reason: "Invalid credentials")
        }
        
        guard user.role == .admin else {
            throw Abort(.unauthorized, reason: "Invalid credentials")
        }
        
        guard try user.verify(password: loginRequest.password) else {
            throw Abort(.unauthorized, reason: "Invalid credentials")
        }
        
        let payload = JWTPayload(id: user.id!, email: user.email, role: user.role.rawValue)
        let token = try req.jwt.sign(payload)
        
        return LoginResponse(
            success: true,
            token: token,
            email: user.email,
            name: nil,
            phone: nil,
            expiresIn: 3600
        )
    }
    
    // Customer Login
    static func customerLogin(req: Request) async throws -> LoginResponse {
        let loginRequest = try req.content.decode(CustomerLoginRequest.self)
        
        guard let user = try await User.query(on: req.db)
            .filter(\.$email == loginRequest.email)
            .first() else {
            throw Abort(.unauthorized, reason: "Invalid credentials")
        }
        
        guard user.role == .customer else {
            throw Abort(.unauthorized, reason: "Invalid credentials")
        }
        
        guard try user.verify(password: loginRequest.password) else {
            throw Abort(.unauthorized, reason: "Invalid credentials")
        }
        
        let customer = try await Customer.query(on: req.db)
            .filter(\.$user.$id == user.id!)
            .first()
        
        let payload = JWTPayload(id: user.id!, email: user.email, role: user.role.rawValue)
        let token = try req.jwt.sign(payload)
        
        return LoginResponse(
            success: true,
            token: token,
            email: user.email,
            name: customer?.name,
            phone: customer?.phone,
            expiresIn: 3600
        )
    }
    
    // Customer Signup
    static func customerSignup(req: Request) async throws -> SignupResponse {
        let signupRequest = try req.content.decode(CustomerSignupRequest.self)
        
        // Check if email already exists
        if let existingUser = try await User.query(on: req.db)
            .filter(\.$email == signupRequest.email)
            .first() {
            throw Abort(.badRequest, reason: "Email already registered")
        }
        
        // Create user
        let user = try User.create(from: signupRequest.email, password: signupRequest.password, role: .customer)
        try await user.save(on: req.db)
        
        // Create customer
        let customer = Customer(userID: user.id!, name: signupRequest.name, phone: signupRequest.phone)
        try await customer.save(on: req.db)
        
        // Generate JWT token
        let payload = JWTPayload(id: user.id!, email: user.email, role: user.role.rawValue)
        let token = try req.jwt.sign(payload)
        
        return SignupResponse(
            success: true,
            message: "Account created successfully",
            token: token,
            name: signupRequest.name,
            phone: signupRequest.phone,
            expiresIn: 3600
        )
    }
    
    // SDK Authentication
    static func sdkAuth(req: Request) async throws -> SDKAuthResponse {
        let authRequest = try req.content.decode(SDKAuthRequest.self)
        
        guard let user = try await User.query(on: req.db)
            .filter(\.$email == authRequest.email)
            .first() else {
            throw Abort(.unauthorized, reason: "Invalid credentials")
        }
        
        guard user.role == .customer else {
            throw Abort(.unauthorized, reason: "SDK authentication is only for customers")
        }
        
        guard try user.verify(password: authRequest.password) else {
            throw Abort(.unauthorized, reason: "Invalid credentials")
        }
        
        // Generate or retrieve API key
        if user.apiKey == nil {
            user.apiKey = generateAPIKey()
            try await user.save(on: req.db)
        }
        
        let customer = try await Customer.query(on: req.db)
            .filter(\.$user.$id == user.id!)
            .first()
        
        // Generate JWT token (optional)
        let payload = JWTPayload(id: user.id!, email: user.email, role: user.role.rawValue)
        let token = try req.jwt.sign(payload)
        
        return SDKAuthResponse(
            success: true,
            apiKey: user.apiKey!,
            token: token,
            name: customer?.name ?? "",
            phone: customer?.phone,
            expiresIn: 3600
        )
    }
    
    private static func generateAPIKey() -> String {
        let characters = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        let keyLength = 32
        var apiKey = "sk-sdk-"
        
        for _ in 0..<keyLength {
            let randomIndex = Int.random(in: 0..<characters.count)
            let character = characters[characters.index(characters.startIndex, offsetBy: randomIndex)]
            apiKey.append(character)
        }
        
        return apiKey
    }
}

