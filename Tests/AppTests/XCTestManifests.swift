import XCTest

#if !canImport(ObjectiveC)
public func allTests() -> [XCTestCaseEntry] {
    return [
        testCase(AuthControllerTests.allTests),
        testCase(CustomerControllerTests.allTests),
        testCase(DashboardControllerTests.allTests),
        testCase(PackControllerTests.allTests),
        testCase(SubscriptionControllerTests.allTests),
        testCase(MiddlewareTests.allTests),
    ]
}
#endif

