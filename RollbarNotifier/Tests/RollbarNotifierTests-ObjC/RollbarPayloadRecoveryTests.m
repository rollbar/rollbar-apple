#import <XCTest/XCTest.h>
#import <sqlite3.h>
#import "../../Sources/RollbarNotifier/RollbarPayloadRepository.h"

@interface RollbarPayloadRecoveryTests : XCTestCase
@end

@implementation RollbarPayloadRecoveryTests {
    NSString *_directory;
    NSString *_path;
}

- (void)setUp {
    [super setUp];
    _directory = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
    _path = [_directory stringByAppendingPathComponent:@"payloads.sqlite"];
}

- (void)tearDown {
    [NSFileManager.defaultManager removeItemAtPath:_directory error:NULL];
    [super tearDown];
}

- (void)testUnavailableStoreRecoversWithoutRestart {
    // A regular file in place of the parent directory fails even as root.
    NSFileManager *files = NSFileManager.defaultManager;
    XCTAssertTrue([files createFileAtPath:_directory contents:nil attributes:nil]);
    RollbarPayloadRepository *repo = [RollbarPayloadRepository persistentRepositoryWithPath:_path];
    XCTAssertEqual([repo getAllPayloads].count, 0u);
    XCTAssertFalse([repo checkIfTableExists_Destinations]);
    XCTAssertEqual([repo getPayloadCount], 0);
    XCTAssertTrue([files removeItemAtPath:_directory error:NULL]);
    XCTAssertTrue([repo checkIfTableExists_Destinations]);
    XCTAssertTrue([repo checkIfTableExists_Payloads]);
}

- (void)testDestinationFromDeletedStoreCannotCreateAnOrphan {
    XCTAssertTrue([NSFileManager.defaultManager createDirectoryAtPath:_directory withIntermediateDirectories:YES attributes:nil error:NULL]);
    RollbarPayloadRepository *repo = [RollbarPayloadRepository persistentRepositoryWithPath:_path];
    NSString *destination = [repo getIDofDestinationWithEndpoint:@"endpoint" andAccesToken:@"token"];
    XCTAssertGreaterThan(destination.length, 0u);
    XCTAssertTrue([NSFileManager.defaultManager removeItemAtPath:_path error:NULL]);
    XCTAssertNil([repo addPayload:@"old" withConfig:@"{}" andDestinationID:destination]);
    XCTAssertNil([repo addPayload:@"invalid" withConfig:@"{}" andDestinationID:@""]);
    XCTAssertEqual([repo getPayloadCount], 0);
    NSString *fresh = [repo getIDofDestinationWithEndpoint:@"endpoint" andAccesToken:@"token"];
    XCTAssertNotNil([repo addPayload:@"new" withConfig:@"{}" andDestinationID:fresh]);
    XCTAssertEqual([repo getPayloadCount], 1);
}

- (void)testRepeatedOpenFailuresAndCacheDirectoryRemoval {
    NSFileManager *files = NSFileManager.defaultManager;
    // An existing directory at the database path forces sqlite3_open_v2 to fail.
    XCTAssertTrue([files createDirectoryAtPath:_path withIntermediateDirectories:YES attributes:nil error:NULL]);
    RollbarPayloadRepository *repo = [RollbarPayloadRepository persistentRepositoryWithPath:_path];
    for (int i = 0; i < 32; i++) {
        XCTAssertNil([repo getDestinationByID:@"1"]);
        XCTAssertFalse([repo removePayloadByID:@"1"]);
    }
    XCTAssertTrue([files removeItemAtPath:_directory error:NULL]);
    XCTAssertNotNil([repo addDestinationWithEndpoint:@"before" andAccesToken:@"token"]);
    XCTAssertTrue([files removeItemAtPath:_directory error:NULL]);
    XCTAssertEqual([repo getAllDestinations].count, 0u);
    XCTAssertNotNil([repo addDestinationWithEndpoint:@"after" andAccesToken:@"token"]);
    XCTAssertTrue([files fileExistsAtPath:_path]);
}

- (void)testSchemaLockPreservesQueuedRowsAndRetriesOnSameRepository {
    @autoreleasepool {
        RollbarPayloadRepository *repo = [RollbarPayloadRepository persistentRepositoryWithPath:_path];
        NSString *destination = [repo getIDofDestinationWithEndpoint:@"endpoint" andAccesToken:@"token"];
        XCTAssertNotNil([repo addPayload:@"one" withConfig:@"{}" andDestinationID:destination]);
        XCTAssertNotNil([repo addPayload:@"two" withConfig:@"{}" andDestinationID:destination]);
    }

    sqlite3 *lock = NULL;
    XCTAssertEqual(sqlite3_open(_path.fileSystemRepresentation, &lock), SQLITE_OK);
    XCTAssertEqual(sqlite3_exec(lock, "BEGIN EXCLUSIVE", NULL, NULL, NULL), SQLITE_OK);
    RollbarPayloadRepository *repo = [RollbarPayloadRepository persistentRepositoryWithPath:_path];
    XCTAssertEqual([repo getPayloadsWithLimit:5].count, 0u);
    XCTAssertFalse([repo removePayloadByID:@"1"]);
    XCTAssertEqual(sqlite3_exec(lock, "ROLLBACK", NULL, NULL, NULL), SQLITE_OK);
    XCTAssertEqual(sqlite3_close(lock), SQLITE_OK);

    NSArray *rows = [repo getPayloadsWithLimit:5];
    XCTAssertEqualObjects([rows valueForKey:@"payload_json"], (@[@"one", @"two"]));
    XCTAssertEqual([repo getAllDestinations].count, 1u);
    XCTAssertTrue([repo removePayloadByID:rows.firstObject[@"id"]]);
    XCTAssertEqualObjects([[repo getAllPayloads] valueForKey:@"payload_json"], (@[@"two"]));
}

@end
