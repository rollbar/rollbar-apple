import Foundation

@objc public class RollbarTestHelper: NSObject {
    
    private static let rollbarUnitTestEnvironment = "Rollbar-Apple-UnitTests";

    // CI sets these from the repository's Actions secrets (as TEST_RUNNER_*
    // for xcodebuild). Without them the tests get a well-formed dummy token:
    // tests that don't reach the API still pass, and the ones that do get 403.
    private static let dummyAccessToken = String(repeating: "0", count: 32);

    private static func accessToken(fromEnvironment name: String) -> String {
        let value = ProcessInfo.processInfo.environment[name] ?? "";
        return value.isEmpty ? dummyAccessToken : value;
    }

    private static let rollbarUnitTestPayloadsAccessToken =
        accessToken(fromEnvironment: "ROLLBAR_ACCESS_TOKEN");
    private static let rollbarUnitTestDeploysWriteAccessToken =
        accessToken(fromEnvironment: "ROLLBAR_DEPLOYS_WRITE_ACCESS_TOKEN");
    private static let rollbarUnitTestDeploysReadAccessToken =
        accessToken(fromEnvironment: "ROLLBAR_DEPLOYS_READ_ACCESS_TOKEN");

    
    @objc public static func getRollbarEnvironment() -> String {
        return RollbarTestHelper.rollbarUnitTestEnvironment;
    }
    
    @objc public static func getRollbarPayloadsAccessToken() -> String {
        return RollbarTestHelper.rollbarUnitTestPayloadsAccessToken;
    }
    
    @objc public static func getRollbarDeploysWriteAccessToken() -> String {
        return RollbarTestHelper.rollbarUnitTestDeploysWriteAccessToken;
    }
    
    @objc public static func getRollbarDeploysReadAccessToken() -> String {
        return RollbarTestHelper.rollbarUnitTestDeploysReadAccessToken;
    }
    
    private override init() {
    }
}
