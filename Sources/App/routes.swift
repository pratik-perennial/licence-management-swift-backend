import Vapor

func routes(_ app: Application) throws {
    
    // Root route
    app.get { req -> RootResponse in
        return RootResponse(
            name: "License Management API",
            version: "1.0.0",
            status: "running",
            endpoints: EndpointsInfo(
                authentication: "/api/admin/login, /api/customer/login, /api/customer/signup",
                admin: "/api/v1/admin/*",
                customer: "/api/v1/customer/*",
                sdk: "/sdk/*"
            )
        )
    }
    
    // Frontend Authentication APIs (No JWT Required)
    app.post("api", "admin", "login", use: AuthController.adminLogin)
    app.post("api", "customer", "login", use: AuthController.customerLogin)
    app.post("api", "customer", "signup", use: AuthController.customerSignup)
    
    // Frontend Dashboard APIs (JWT Required, Admin Only)
    let adminProtected = app.grouped(JWTAuthMiddleware()).grouped(AdminMiddleware())
    adminProtected.get("api", "v1", "admin", "dashboard", use: DashboardController.getDashboard)
    
    // Customer Management (Admin Only)
    adminProtected.get("api", "v1", "admin", "customers", use: CustomerController.list)
    adminProtected.post("api", "v1", "admin", "customers", use: CustomerController.create)
    adminProtected.get("api", "v1", "admin", "customers", ":customer_id", use: CustomerController.get)
    adminProtected.put("api", "v1", "admin", "customers", ":customer_id", use: CustomerController.update)
    adminProtected.delete("api", "v1", "admin", "customers", ":customer_id", use: CustomerController.delete)
    
    // Subscription Pack Management (Admin Only)
    adminProtected.get("api", "v1", "admin", "subscription-packs", use: PackController.list)
    adminProtected.post("api", "v1", "admin", "subscription-packs", use: PackController.create)
    adminProtected.get("api", "v1", "admin", "subscription-packs", ":pack_id", use: PackController.get)
    adminProtected.put("api", "v1", "admin", "subscription-packs", ":pack_id", use: PackController.update)
    adminProtected.delete("api", "v1", "admin", "subscription-packs", ":pack_id", use: PackController.delete)
    
    // Subscription Assignment Management (Admin Only)
    adminProtected.get("api", "v1", "admin", "subscriptions", use: SubscriptionController.list)
    adminProtected.post("api", "v1", "admin", "subscriptions", ":subscription_id", "approve", use: SubscriptionController.approve)
    adminProtected.post("api", "v1", "admin", "customers", ":customer_id", "assign-subscription", use: SubscriptionController.assign)
    adminProtected.delete("api", "v1", "admin", "customers", ":customer_id", "subscription", ":subscription_id", use: SubscriptionController.unassign)
    
    // Customer Self-Service APIs (JWT Required, Customer Only)
    let customerProtected = app.grouped(JWTAuthMiddleware()).grouped(CustomerMiddleware())
    customerProtected.get("api", "v1", "customer", "subscription", use: SubscriptionController.getCurrent)
    customerProtected.post("api", "v1", "customer", "subscription", use: SubscriptionController.request)
    customerProtected.delete("api", "v1", "customer", "subscription", use: SubscriptionController.deactivate)
    customerProtected.get("api", "v1", "customer", "subscription-history", use: SubscriptionController.history)
    
    // SDK APIs
    // SDK Authentication (No Auth Required)
    app.post("sdk", "auth", "login", use: AuthController.sdkAuth)
    
    // SDK Subscription Operations (API Key Required)
    let sdkProtected = app.grouped(APIKeyMiddleware())
    sdkProtected.get("sdk", "v1", "subscription", use: SubscriptionController.getCurrent)
    sdkProtected.post("sdk", "v1", "subscription", use: SubscriptionController.sdkRequest)
    sdkProtected.delete("sdk", "v1", "subscription", use: SubscriptionController.deactivate)
    sdkProtected.get("sdk", "v1", "subscription-history", use: SubscriptionController.history)
}

