import Vapor

struct AdminLoginRequest: Content {
    let email: String
    let password: String
}

struct CustomerLoginRequest: Content {
    let email: String
    let password: String
}

struct CustomerSignupRequest: Content {
    let name: String
    let email: String
    let password: String
    let phone: String
}

struct LoginResponse: Content {
    let success: Bool
    let token: String
    let email: String?
    let name: String?
    let phone: String?
    let expiresIn: Int
    
    enum CodingKeys: String, CodingKey {
        case success, token, email, name, phone
        case expiresIn = "expires_in"
    }
}

struct SignupResponse: Content {
    let success: Bool
    let message: String
    let token: String
    let name: String
    let phone: String
    let expiresIn: Int
    
    enum CodingKeys: String, CodingKey {
        case success, message, token, name, phone
        case expiresIn = "expires_in"
    }
}

struct SDKAuthRequest: Content {
    let email: String
    let password: String
}

struct SDKAuthResponse: Content {
    let success: Bool
    let apiKey: String
    let token: String?
    let name: String
    let phone: String?
    let expiresIn: Int
    
    enum CodingKeys: String, CodingKey {
        case success, apiKey = "api_key", token, name, phone
        case expiresIn = "expires_in"
    }
}

