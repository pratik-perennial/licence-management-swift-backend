# Swift Backend Setup Guide

## Step-by-Step Setup Procedure

### Prerequisites

1. **Install Swift 5.9+**
   - macOS: Install Xcode 15+ from App Store
   - Linux: Follow [Swift.org installation guide](https://www.swift.org/download/)
   - Verify installation: `swift --version`

2. **Install Docker** (optional, for containerized deployment)
   - Download from [Docker Desktop](https://www.docker.com/products/docker-desktop)

### Step 1: Navigate to Project Directory

```bash
cd swift-backend
```

### Step 2: Configure Environment

Create a `.env` file (or copy from `.env.example`):

```bash
cp .env.example .env
```

Edit `.env` and set:
- `JWT_SECRET`: A secure random string for JWT signing
- `DATABASE_URL`: (Optional) PostgreSQL connection string, or leave for SQLite
- `ADMIN_EMAIL`: Admin login email (default: admin@example.com)
- `ADMIN_PASSWORD`: Admin login password (default: admin123)

### Step 3: Resolve Dependencies

```bash
swift package resolve
```

This downloads all required dependencies (Vapor, Fluent, JWT, etc.)

### Step 4: Build the Project

```bash
swift build
```

This compiles the Swift code and all dependencies.

### Step 5: Run Database Migrations

Migrations run automatically on first startup. The database file (`db.sqlite`) will be created automatically.

### Step 6: Start the Server

```bash
swift run
```

The server will start on `http://localhost:8080`

### Step 7: Verify Installation

Test the admin login endpoint:

```bash
curl -X POST http://localhost:8080/api/admin/login \
  -H "Content-Type: application/json" \
  -d '{"email":"admin@example.com","password":"admin123"}'
```

You should receive a JWT token in the response.

## Development Workflow

### Running in Development Mode

```bash
swift run
```

The server will automatically reload on code changes when using Xcode or Vapor's watch mode.

### Running Tests

```bash
swift test
```

### Building for Production

```bash
swift build -c release
```

The executable will be at `.build/release/App`

## Docker Deployment

### Build Docker Image

```bash
docker build -t license-management-backend .
```

### Run Docker Container

```bash
docker run -p 8080:8080 \
  -e JWT_SECRET=your-secret-key \
  -e DATABASE_URL=postgres://user:pass@host:5432/dbname \
  license-management-backend
```

## Project Structure Overview

```
swift-backend/
├── Sources/App/
│   ├── main.swift              # Entry point
│   ├── configure.swift          # App configuration
│   ├── routes.swift             # API routes
│   ├── Models/                  # Database models
│   ├── Controllers/             # Request handlers
│   ├── Middleware/              # Auth & security
│   ├── DTOs/                    # Request/Response models
│   └── Migrations/              # Database migrations
├── Package.swift                # Dependencies
└── README.md                    # Documentation
```

## API Endpoints

### Frontend APIs

- **POST** `/api/admin/login` - Admin login
- **POST** `/api/customer/login` - Customer login
- **POST** `/api/customer/signup` - Customer registration
- **GET** `/api/v1/admin/dashboard` - Admin dashboard (JWT required)
- **GET** `/api/v1/admin/customers` - List customers (Admin, JWT required)
- **GET** `/api/v1/admin/subscription-packs` - List packs (Admin, JWT required)
- **GET** `/api/v1/customer/subscription` - Get current subscription (Customer, JWT required)

### SDK APIs

- **POST** `/sdk/auth/login` - SDK authentication (generates API key)
- **GET** `/sdk/v1/subscription` - Get subscription (API key required)
- **POST** `/sdk/v1/subscription` - Request subscription (API key required)
- **DELETE** `/sdk/v1/subscription` - Deactivate subscription (API key required)

See `openapi.yaml` in the parent directory for complete API documentation.

## Troubleshooting

### Common Issues

1. **"Package.swift: error: manifest parse error"**
   - Ensure Swift 5.9+ is installed
   - Check Package.swift syntax

2. **"Could not resolve dependencies"**
   - Check internet connection
   - Run `swift package clean` and try again

3. **"Database locked"**
   - Stop other instances of the app
   - Delete `db.sqlite` and restart (data will be lost)

4. **"Port 8080 already in use"**
   - Change port in `configure.swift` or stop other services on port 8080

## Next Steps

1. Review the API documentation in `openapi.yaml`
2. Test all endpoints using Postman or curl
3. Set up PostgreSQL for production
4. Configure proper JWT secret and admin credentials
5. Set up CI/CD pipeline
6. Deploy to your hosting platform

## Support

For issues or questions, refer to:
- [Vapor Documentation](https://docs.vapor.codes)
- [Fluent Documentation](https://docs.vapor.codes/fluent)
- Project README.md

