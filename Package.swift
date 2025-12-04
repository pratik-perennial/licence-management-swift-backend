// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "LicenseManagementBackend",
    platforms: [
        .macOS(.v13)
    ],
    dependencies: [
        // Vapor web framework
        .package(url: "https://github.com/vapor/vapor.git", from: "4.89.0"),
        // Fluent ORM for database
        .package(url: "https://github.com/vapor/fluent.git", from: "4.8.0"),
        // Fluent SQLite driver
        .package(url: "https://github.com/vapor/fluent-sqlite-driver.git", from: "4.4.0"),
        // Fluent PostgreSQL driver (optional, for production)
        .package(url: "https://github.com/vapor/fluent-postgres-driver.git", from: "2.7.0"),
        // JWT authentication
        .package(url: "https://github.com/vapor/jwt.git", from: "4.2.0"),
        // BCrypt for password hashing
        .package(url: "https://github.com/vapor/bcrypt.git", from: "1.0.0"),
    ],
    targets: [
        .executableTarget(
            name: "App",
            dependencies: [
                .product(name: "Vapor", package: "vapor"),
                .product(name: "Fluent", package: "fluent"),
                .product(name: "FluentSQLiteDriver", package: "fluent-sqlite-driver"),
                .product(name: "FluentPostgresDriver", package: "fluent-postgres-driver"),
                .product(name: "JWT", package: "jwt"),
                .product(name: "BCrypt", package: "bcrypt"),
            ],
            swiftSettings: [
                .unsafeFlags(["-cross-module-optimization"], .when(configuration: .release))
            ]
        ),
        .testTarget(
            name: "AppTests",
            dependencies: [
                .target(name: "App"),
                .product(name: "XCTVapor", package: "vapor"),
            ],
            path: "Tests/AppTests"
        )
    ]
)

