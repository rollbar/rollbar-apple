import Foundation

@objc public class RollbarTestHelper: NSObject {

    private static let rollbarUnitTestEnvironment = "Rollbar-Apple-UnitTests";

    // Fake tokens. The tests talk to RollbarMockAPI, never to api.rollbar.com,
    // so no real token is needed. They are 32 characters long, like a legacy
    // token, and distinct, so tests can tell which one a request carried.
    private static let rollbarUnitTestPayloadsAccessToken = "00000000000000000000000000000001";
    private static let rollbarUnitTestDeploysWriteAccessToken = "00000000000000000000000000000002";
    private static let rollbarUnitTestDeploysReadAccessToken = "00000000000000000000000000000003";


    @objc public static func getRollbarEnvironment() -> String {
        return RollbarTestHelper.rollbarUnitTestEnvironment;
    }

    // Each token getter installs RollbarMockAPI, so a test that sends anything
    // with one of these tokens reaches the mock instead of the network.

    @objc public static func getRollbarPayloadsAccessToken() -> String {
        RollbarMockAPI.install();
        return RollbarTestHelper.rollbarUnitTestPayloadsAccessToken;
    }

    @objc public static func getRollbarDeploysWriteAccessToken() -> String {
        RollbarMockAPI.install();
        return RollbarTestHelper.rollbarUnitTestDeploysWriteAccessToken;
    }

    @objc public static func getRollbarDeploysReadAccessToken() -> String {
        RollbarMockAPI.install();
        return RollbarTestHelper.rollbarUnitTestDeploysReadAccessToken;
    }

    private override init() {
    }
}
