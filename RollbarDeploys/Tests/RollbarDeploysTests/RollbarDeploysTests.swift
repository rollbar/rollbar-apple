import XCTest
import Foundation
import UnitTesting
@testable import RollbarDeploys

final class RollbarDeploysTests: XCTestCase {

    // These tests run against RollbarMockAPI (installed by RollbarTestHelper),
    // not the live API: they check the requests the manager sends and how it
    // reads the documented responses.
    override func setUp() {
        super.setUp()
        RollbarMockAPI.install()
        RollbarMockAPI.clearRequests()
    }
    
    func testDeploymentDto() {
        
        let environment = RollbarTestHelper.getRollbarEnvironment();
        let comment = "a new deploy";
        let revision = "a_revision";
        let localUsername = "UnitTestRunner";
        let rollbarUsername = "rollbar";
        
        let deployment = RollbarDeployment(
            environment:environment,
            comment:comment,
            revision:revision,
            localUserName:localUsername,
            rollbarUserName:rollbarUsername
        );

        XCTAssertTrue(nil != deployment)

        XCTAssertTrue(nil != deployment?.environment)
        XCTAssertTrue(nil != deployment?.comment)
        XCTAssertTrue(nil != deployment?.revision)
        XCTAssertTrue(nil != deployment?.localUsername)
        XCTAssertTrue(nil != deployment?.rollbarUsername)
        
        XCTAssertTrue(environment == deployment?.environment)
        XCTAssertTrue(comment == deployment?.comment)
        XCTAssertTrue(revision == deployment?.revision)
        XCTAssertTrue(localUsername == deployment?.localUsername)
        XCTAssertTrue(rollbarUsername == deployment?.rollbarUsername)
    }
    
    func testDeploymentRegistration() {
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        
        let environment = RollbarTestHelper.getRollbarEnvironment();
        let comment = "a new deploy at \(dateFormatter.string(from:Date.init()))";
        let revision = "a_revision";
        let localUsername = "UnitTestRunner";
        let rollbarUsername = "rollbar";
        
        let observer = RollbarDeploysObserver();
        
        let deployment = RollbarDeployment(
            environment:environment,
            comment:comment,
            revision:revision,
            localUserName:localUsername,
            rollbarUserName:rollbarUsername
        );
        
        let deploysManager = RollbarDeploysManager(
            writeAccessToken:RollbarTestHelper.getRollbarDeploysWriteAccessToken(),
            readAccessToken:RollbarTestHelper.getRollbarDeploysReadAccessToken(),
            deploymentRegistrationObserver:observer,
            deploymentDetailsObserver:observer,
            deploymentDetailsPageObserver:observer
        );
        
        deploysManager.register(deployment!);

        XCTAssertEqual(RollbarMockAPI.requests.count, 1)
        let request = RollbarMockAPI.requests[0]
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/1/deploy")
        XCTAssertEqual(request.value(forHTTPHeaderField: "X-Rollbar-Access-Token"),
                       RollbarTestHelper.getRollbarDeploysWriteAccessToken())
        let body = try? JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any]
        XCTAssertEqual(body?["environment"] as? String, environment)
        XCTAssertEqual(body?["revision"] as? String, revision)
        XCTAssertEqual(body?["comment"] as? String, comment)

        XCTAssertEqual(observer.registrationResult?.outcome, .success)
        XCTAssertEqual(observer.registrationResult?.deploymentId, "\(RollbarMockAPI.registeredDeployId)")
    }

    func testGetDeploymentDetailsById() {

        let testDeploymentId = "23922850";

        let observer = RollbarDeploysObserver();

        let deploysManager = RollbarDeploysManager(
            writeAccessToken:RollbarTestHelper.getRollbarDeploysWriteAccessToken(),
            readAccessToken:RollbarTestHelper.getRollbarDeploysReadAccessToken(),
            deploymentRegistrationObserver:observer,
            deploymentDetailsObserver:observer,
            deploymentDetailsPageObserver:observer
        );

        deploysManager.getDeploymentWithDeployId(testDeploymentId);

        XCTAssertEqual(RollbarMockAPI.requests.count, 1)
        let request = RollbarMockAPI.requests[0]
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/1/deploy/\(testDeploymentId)")
        XCTAssertTrue(request.url?.query?.contains(
            "access_token=\(RollbarTestHelper.getRollbarDeploysReadAccessToken())") ?? false)

        XCTAssertEqual(observer.detailsResult?.outcome, .success)
        XCTAssertEqual(observer.detailsResult?.deployment?.deployId, testDeploymentId)
        XCTAssertEqual(observer.detailsResult?.deployment?.revision, "a_revision")
    }

    func testGetDeploymentsPage() {
        
        let observer = RollbarDeploysObserver();

        let deploysManager = RollbarDeploysManager(
            writeAccessToken:RollbarTestHelper.getRollbarDeploysWriteAccessToken(),
            readAccessToken:RollbarTestHelper.getRollbarDeploysReadAccessToken(),
            deploymentRegistrationObserver:observer,
            deploymentDetailsObserver:observer,
            deploymentDetailsPageObserver:observer
        );

        deploysManager.getDeploymentsPageNumber(2);

        XCTAssertEqual(RollbarMockAPI.requests.count, 1)
        let request = RollbarMockAPI.requests[0]
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/1/deploys")
        XCTAssertTrue(request.url?.query?.contains("page=2") ?? false)
        XCTAssertTrue(request.url?.query?.contains(
            "access_token=\(RollbarTestHelper.getRollbarDeploysReadAccessToken())") ?? false)

        XCTAssertEqual(observer.pageResult?.outcome, .success)
        XCTAssertEqual(observer.pageResult?.pageNumber, 2)
        XCTAssertEqual(observer.pageResult?.deployments?.count, 1)
    }

    func testExample() {
        // This is an example of a functional test case.
        // Use XCTAssert and related functions to verify your tests produce the correct
        // results.
        //XCTAssertEqual(RollbarDeploys().text, "Hello, World!")
    }

    static var allTests = [
        ("testExample", testExample),
    ]
}
