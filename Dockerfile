# Build stage
FROM swift:5.9-focal as build

WORKDIR /build

# Copy Package files
COPY Package.swift ./
COPY Package.resolved* ./

# Resolve dependencies
RUN swift package resolve

# Copy source code
COPY Sources ./Sources

# Build
RUN swift build -c release

# Runtime stage
FROM swift:5.9-focal-slim

WORKDIR /app

# Copy built executable
COPY --from=build /build/.build/release/App /app/App

# Set executable permissions
RUN chmod +x /app/App

# Expose port
EXPOSE 8080

# Run the app
CMD ["./App", "serve", "--env", "production", "--hostname", "0.0.0.0", "--port", "8080"]

