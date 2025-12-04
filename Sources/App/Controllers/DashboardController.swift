import Vapor
import Fluent

struct DashboardController {
    
    static func getDashboard(req: Request) async throws -> DashboardResponse {
        // Total customers (not deleted)
        let totalCustomers = try await Customer.query(on: req.db)
            .filter(\.$deletedAt == nil)
            .count()
        
        // Active subscriptions
        let activeSubscriptions = try await Subscription.query(on: req.db)
            .filter(\.$status == .active)
            .count()
        
        // Pending requests
        let pendingRequests = try await Subscription.query(on: req.db)
            .filter(\.$status == .requested)
            .count()
        
        // Total revenue (sum of all active subscription pack prices)
        let activeSubs = try await Subscription.query(on: req.db)
            .filter(\.$status == .active)
            .with(\.$pack)
            .all()
        
        let totalRevenue = try await activeSubs.asyncMap { subscription -> Double in
            let pack = try await subscription.$pack.get(on: req.db)
            return pack.price
        }.reduce(0, +)
        
        // Recent activities (last 10 subscription changes)
        let recentSubscriptions = try await Subscription.query(on: req.db)
            .with(\.$customer) { customer in
                customer.with(\.$user)
            }
            .with(\.$pack)
            .sort(\.$updatedAt, .descending)
            .limit(10)
            .all()
        
        let recentActivities = try await recentSubscriptions.asyncMap { subscription -> ActivityItem in
            let customer = try await subscription.$customer.get(on: req.db)
            let user = try await customer.$user.get(on: req.db)
            let pack = try await subscription.$pack.get(on: req.db)
            
            let activityType: String
            switch subscription.status {
            case .requested:
                activityType = "subscription_requested"
            case .approved:
                activityType = "subscription_approved"
            case .active:
                activityType = "subscription_activated"
            case .inactive:
                activityType = "subscription_deactivated"
            case .expired:
                activityType = "subscription_expired"
            }
            
            return ActivityItem(
                type: activityType,
                customer: customer.name,
                pack: pack.name,
                timestamp: subscription.updatedAt ?? subscription.createdAt ?? Date()
            )
        }
        
        return DashboardResponse(
            success: true,
            data: DashboardData(
                totalCustomers: totalCustomers,
                activeSubscriptions: activeSubscriptions,
                pendingRequests: pendingRequests,
                totalRevenue: totalRevenue,
                recentActivities: recentActivities
            )
        )
    }
}

struct DashboardResponse: Content {
    let success: Bool
    let data: DashboardData
}

struct DashboardData: Content {
    let totalCustomers: Int
    let activeSubscriptions: Int
    let pendingRequests: Int
    let totalRevenue: Double
    let recentActivities: [ActivityItem]
}

struct ActivityItem: Content {
    let type: String
    let customer: String
    let pack: String
    let timestamp: Date
}

// Helper extension for async map
extension Sequence {
    func asyncMap<T>(
        _ transform: @escaping (Element) async throws -> T
    ) async rethrows -> [T] {
        var results: [T] = []
        for element in self {
            try await results.append(transform(element))
        }
        return results
    }
}

