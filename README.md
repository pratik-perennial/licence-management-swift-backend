# License Management System - Swift Backend

A comprehensive backend API built with Swift and Vapor framework for managing licenses, subscriptions, and customers.

## Technology Stack

- **Framework**: Vapor 4 (Swift web framework)
- **Database**: SQLite (development) / PostgreSQL (production)
- **ORM**: Fluent
- **Authentication**: JWT tokens + API Keys
- **Password Hashing**: BCrypt

## Project Structure

```
swift-backend/
├── Sources/
│   └── App/
│       ├── main.swift              # Application entry point
│       ├── configure.swift          # Application configuration
│       ├── routes.swift             # Route definitions
│       ├── Models/                 # Database models
│       │   ├── User.swift
│       │   ├── Customer.swift
│       │   ├── SubscriptionPack.swift
│       │   └── Subscription.swift
│       ├── Controllers/            # Request handlers
│       │   ├── AuthController.swift
│       │   ├── CustomerController.swift
│       │   ├── DashboardController.swift
│       │   ├── PackController.swift
│       │   └── SubscriptionController.swift
│       ├── Middleware/             # Custom middleware
│       │   ├── JWTAuthMiddleware.swift
│       │   ├── APIKeyMiddleware.swift
│       │   └── RoleMiddleware.swift
│       ├── DTOs/                   # Data Transfer Objects
│       │   └── (Request/Response models)
│       └── Migrations/             # Database migrations
│           └── CreateTables.swift
└── Package.swift                   # Swift package dependencies
```

## Features

### 1. User Management & Authentication
- Admin and Customer login with JWT tokens
- Customer registration
- SDK authentication with API keys
- Role-based access control

### 2. Subscription Pack Management
- CRUD operations for subscription packs
- Soft delete support
- Pagination and filtering

### 3. Customer Management
- Customer CRUD operations (Admin only)
- Search and pagination
- Soft delete support

### 4. Subscription Lifecycle Management
- Request, approve, activate, deactivate subscriptions
- Single active subscription per customer enforcement
- Automatic expiry handling

### 5. Dashboard
- Admin dashboard with analytics
- Recent activities tracking

### 6. SDK Integration
- API key-based authentication
- Simplified endpoints for mobile/desktop apps
- Customer data isolation

## Setup Instructions

### Prerequisites

- Swift 5.9 or later
- Xcode 15+ (for macOS)
- SQLite (included) or PostgreSQL (for production)

### Installation

1. Clone the repository
2. Navigate to the swift-backend directory:
   ```bash
   cd swift-backend
   ```

3. Build the project:
   ```bash
   swift build
   ```

4. Run the application:
   ```bash
   swift run
   ```

The server will start on `http://localhost:8080`

### Database Setup

The application uses SQLite by default for development. The database file will be created automatically at `db.sqlite` in the project root.

For production, configure PostgreSQL in `configure.swift`.

### Environment Variables

Create a `.env` file in the project root:

```env
JWT_SECRET=your-secret-key-here
DATABASE_URL=sqlite:///db.sqlite
```

## API Endpoints

### Frontend APIs

- **Authentication**: `/api/admin/login`, `/api/customer/login`, `/api/customer/signup`
- **Dashboard**: `/api/v1/admin/dashboard` (JWT required)
- **Customer Management**: `/api/v1/admin/customers/*` (JWT required, Admin only)
- **Pack Management**: `/api/v1/admin/subscription-packs/*` (JWT required, Admin only)
- **Subscription Management**: `/api/v1/admin/subscriptions/*` (JWT required, Admin only)
- **Customer Self-Service**: `/api/v1/customer/subscription/*` (JWT required)

### SDK APIs

- **Authentication**: `/sdk/auth/login` (generates API key)
- **Subscription Operations**: `/sdk/v1/subscription/*` (API key required)

## Testing

Run tests with:
```bash
swift test
```

## Deployment

The application can be deployed using Docker or directly on a server with Swift runtime.

For Docker deployment, create a `Dockerfile` based on the official Swift Docker images.

## License

See LICENSE file for details.

