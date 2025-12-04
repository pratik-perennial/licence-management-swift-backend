import Vapor
import Fluent
import FluentSQLiteDriver
import FluentPostgresDriver
import JWT

public func configure(_ app: Application) throws {
    // Configure database
    if let databaseURL = Environment.get("DATABASE_URL") {
        // PostgreSQL for production
        try app.databases.use(.postgres(url: databaseURL), as: .psql)
    } else {
        // SQLite for development
        app.databases.use(.sqlite(.file("db.sqlite")), as: .sqlite)
    }
    
    // Configure migrations
    app.migrations.add(CreateTables())
    app.migrations.add(SeedAdminUser())
    
    // Run migrations on startup
    try app.autoMigrate().wait()
    
    // Register routes
    try routes(app)
    
    // Configure JWT
    app.jwt.signers.use(.hs256(key: Environment.get("JWT_SECRET") ?? "default-secret-key-change-in-production"))
    
    // Configure CORS if needed
    var allowedHeaders: [HTTPHeaders.Name] = [.accept, .authorization, .contentType, .origin, .xRequestedWith, .userAgent, .accessControlAllowOrigin]
    allowedHeaders.append(HTTPHeaders.Name("X-API-Key"))
    let corsConfiguration = CORSMiddleware.Configuration(
        allowedOrigin: .all,
        allowedMethods: [.GET, .POST, .PUT, .OPTIONS, .DELETE, .PATCH],
        allowedHeaders: allowedHeaders
    )
    let cors = CORSMiddleware(configuration: corsConfiguration)
    app.middleware.use(cors, at: .beginning)
    
    // Error middleware
    app.middleware.use(ErrorMiddleware.default(environment: app.environment))
}

