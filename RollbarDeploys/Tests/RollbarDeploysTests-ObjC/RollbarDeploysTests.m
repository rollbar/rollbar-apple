#import <XCTest/XCTest.h>

@import UnitTesting;
@import RollbarDeploys;

@interface RollbarDeploysObserver : NSObject
    <RollbarDeploymentRegistrationObserver,
    RollbarDeploymentDetailsObserver,
    RollbarDeploymentDetailsPageObserver>
@property (nonatomic, strong) RollbarDeploymentRegistrationResult *registrationResult;
@property (nonatomic, strong) RollbarDeploymentDetailsResult *detailsResult;
@property (nonatomic, strong) RollbarDeploymentDetailsPageResult *pageResult;
@end

@implementation RollbarDeploysObserver

- (void)onRegisterDeploymentCompleted:(nonnull RollbarDeploymentRegistrationResult *)result {
    self.registrationResult = result;
    NSLog(@"result: %@", result);
    NSLog(@"result.description: %@", result.description);
    NSLog(@"result.outcome: %li", result.outcome);
    NSLog(@"result.deploymentId: %@", result.deploymentId);
}

- (void)onGetDeploymentDetailsCompleted:(nonnull RollbarDeploymentDetailsResult *)result {
    self.detailsResult = result;
    NSLog(@"result: %@", result);
    NSLog(@"result.description: %@", result.description);
    NSLog(@"result.outcome: %li", result.outcome);
    NSLog(@"result.deployment.deployId: %@", result.deployment.deployId);
    NSLog(@"result.deployment.projectId: %@", result.deployment.projectId);
    NSLog(@"result.deployment.revision: %@", result.deployment.revision);
    NSLog(@"result.deployment.startTime: %@", result.deployment.startTime);
    NSLog(@"result.deployment.endTime: %@", result.deployment.endTime);
}

- (void)onGetDeploymentDetailsPageCompleted:(nonnull RollbarDeploymentDetailsPageResult *)result {
    self.pageResult = result;
    NSLog(@"result: %@", result);
    NSLog(@"result.description: %@", result.description);
    NSLog(@"result.outcome: %li", result.outcome);
    NSLog(@"result.pageNumber: %li", result.pageNumber);
    NSLog(@"result.deployments.count: %li", result.deployments.count);
    NSLog(@"result.deployments.firstObject.description: %@", result.deployments.firstObject.description);
}

@end


@interface RollbarDeploysTests : XCTestCase
@end

@implementation RollbarDeploysTests

// These tests run against RollbarMockAPI (installed by RollbarTestHelper), not
// the live API: they check the requests the manager sends and how it reads
// the documented responses.
- (void)setUp {
    [super setUp];
    [RollbarMockAPI install];
    [RollbarMockAPI clearRequests];
}

- (void)testDeploymentDto {
    NSString * const environment = [RollbarTestHelper getRollbarEnvironment];
    NSString * const comment = @"a new deploy";
    NSString * const revision = @"a_revision";
    NSString * const localUsername = @"UnitTestRunner";
    NSString * const rollbarUsername = @"rollbar";
    
    RollbarDeployment *deployment = [[RollbarDeployment alloc] initWithEnvironment:environment
                                                                           comment:comment
                                                                          revision:revision
                                                                     localUserName:localUsername
                                                                   rollbarUserName:rollbarUsername];
    
    XCTAssertTrue(nil != deployment.environment);
    XCTAssertTrue(nil != deployment.comment);
    XCTAssertTrue(nil != deployment.revision);
    XCTAssertTrue(nil != deployment.localUsername);
    XCTAssertTrue(nil != deployment.rollbarUsername);
    
    XCTAssertTrue(environment == deployment.environment);
    XCTAssertTrue(comment == deployment.comment);
    XCTAssertTrue(revision == deployment.revision);
    XCTAssertTrue(localUsername == deployment.localUsername);
    XCTAssertTrue(rollbarUsername == deployment.rollbarUsername);
}

- (void)testDeploymentRegistration {
    NSDateFormatter *dateFormatter=[[NSDateFormatter alloc] init];
    [dateFormatter setDateFormat:@"yyyy-MM-dd HH:mm:ss"];
    
    NSString * const environment = [RollbarTestHelper getRollbarEnvironment];
    NSString * const comment =
        [NSString stringWithFormat:@"a new deploy at %@", [dateFormatter stringFromDate:[NSDate date]]];
    NSString * const revision = @"a_revision";
    NSString * const localUsername = @"UnitTestRunner";
    NSString * const rollbarUsername = @"rollbar";
    
    RollbarDeploysObserver *observer = [[RollbarDeploysObserver alloc] init];
    RollbarDeployment *deployment = [[RollbarDeployment alloc] initWithEnvironment:environment
                                                                           comment:comment
                                                                          revision:revision
                                                                     localUserName:localUsername
                                                                   rollbarUserName:rollbarUsername];
    RollbarDeploysManager *deploysManager =
        [[RollbarDeploysManager alloc] initWithWriteAccessToken:[RollbarTestHelper getRollbarDeploysWriteAccessToken]
                                                readAccessToken:[RollbarTestHelper getRollbarDeploysReadAccessToken]
                                 deploymentRegistrationObserver:observer
                                      deploymentDetailsObserver:observer
                                  deploymentDetailsPageObserver:observer
         ];
    [deploysManager registerDeployment:deployment];

    XCTAssertEqual(RollbarMockAPI.requests.count, 1);
    NSURLRequest *request = RollbarMockAPI.requests.firstObject;
    XCTAssertEqualObjects(request.HTTPMethod, @"POST");
    XCTAssertEqualObjects(request.URL.path, @"/api/1/deploy");
    XCTAssertEqualObjects([request valueForHTTPHeaderField:@"X-Rollbar-Access-Token"],
                          [RollbarTestHelper getRollbarDeploysWriteAccessToken]);
    NSDictionary *body = [NSJSONSerialization JSONObjectWithData:request.HTTPBody options:0 error:nil];
    XCTAssertEqualObjects(body[@"environment"], environment);
    XCTAssertEqualObjects(body[@"revision"], revision);
    XCTAssertEqualObjects(body[@"comment"], comment);

    XCTAssertEqual(observer.registrationResult.outcome, RollbarDeployApiCall_Success);
    XCTAssertEqualObjects(observer.registrationResult.deploymentId,
                          ([NSString stringWithFormat:@"%ld", (long)RollbarMockAPI.registeredDeployId]));
}

- (void)testGetDeploymentDetailsById {
    NSString * const testDeploymentId = @"23922850";
    RollbarDeploysObserver *observer = [[RollbarDeploysObserver alloc] init];
    RollbarDeploysManager *deploysManager =
    [[RollbarDeploysManager alloc] initWithWriteAccessToken:[RollbarTestHelper getRollbarDeploysWriteAccessToken]
                                            readAccessToken:[RollbarTestHelper getRollbarDeploysReadAccessToken]
                             deploymentRegistrationObserver:observer
                                  deploymentDetailsObserver:observer
                              deploymentDetailsPageObserver:observer
     ];
    [deploysManager getDeploymentWithDeployId:testDeploymentId];

    XCTAssertEqual(RollbarMockAPI.requests.count, 1);
    NSURLRequest *request = RollbarMockAPI.requests.firstObject;
    XCTAssertEqualObjects(request.HTTPMethod, @"GET");
    XCTAssertEqualObjects(request.URL.path, ([NSString stringWithFormat:@"/api/1/deploy/%@", testDeploymentId]));
    XCTAssertTrue([request.URL.query containsString:
                   [@"access_token=" stringByAppendingString:[RollbarTestHelper getRollbarDeploysReadAccessToken]]]);

    XCTAssertEqual(observer.detailsResult.outcome, RollbarDeployApiCall_Success);
    XCTAssertEqualObjects(observer.detailsResult.deployment.deployId, testDeploymentId);
    XCTAssertEqualObjects(observer.detailsResult.deployment.revision, @"a_revision");
}

- (void)testGetDeploymentsPage {
    RollbarDeploysObserver *observer = [[RollbarDeploysObserver alloc] init];
    RollbarDeploysManager *deploysManager =
    [[RollbarDeploysManager alloc] initWithWriteAccessToken:[RollbarTestHelper getRollbarDeploysWriteAccessToken]
                                            readAccessToken:[RollbarTestHelper getRollbarDeploysReadAccessToken]
                             deploymentRegistrationObserver:observer
                                  deploymentDetailsObserver:observer
                              deploymentDetailsPageObserver:observer
     ];
    [deploysManager getDeploymentsPageNumber:2];

    XCTAssertEqual(RollbarMockAPI.requests.count, 1);
    NSURLRequest *request = RollbarMockAPI.requests.firstObject;
    XCTAssertEqualObjects(request.HTTPMethod, @"GET");
    XCTAssertEqualObjects(request.URL.path, @"/api/1/deploys");
    XCTAssertTrue([request.URL.query containsString:@"page=2"]);
    XCTAssertTrue([request.URL.query containsString:
                   [@"access_token=" stringByAppendingString:[RollbarTestHelper getRollbarDeploysReadAccessToken]]]);

    XCTAssertEqual(observer.pageResult.outcome, RollbarDeployApiCall_Success);
    XCTAssertEqual(observer.pageResult.pageNumber, 2);
    XCTAssertEqual(observer.pageResult.deployments.count, 1);
}

@end

