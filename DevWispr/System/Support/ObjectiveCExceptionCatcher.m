//
//  ObjectiveCExceptionCatcher.m
//  DevWispr
//

#import "ObjectiveCExceptionCatcher.h"

static NSString * const DVWObjectiveCExceptionDomain = @"com.devwispr.objc-exception";
static NSString * const DVWObjectiveCExceptionNameKey = @"ObjectiveCExceptionName";
static NSString * const DVWObjectiveCExceptionReasonKey = @"ObjectiveCExceptionReason";

@implementation ObjectiveCExceptionCatcher

+ (NSError *)catchException:(NS_NOESCAPE DVWNoEscapeBlock)block {
    @try {
        block();
        return nil;
    } @catch (NSException *exception) {
        NSMutableDictionary *userInfo = [NSMutableDictionary dictionary];
        userInfo[NSLocalizedDescriptionKey] = exception.reason ?: @"Objective-C exception";
        userInfo[DVWObjectiveCExceptionNameKey] = exception.name;
        userInfo[DVWObjectiveCExceptionReasonKey] = exception.reason ?: @"";
        return [NSError errorWithDomain:DVWObjectiveCExceptionDomain code:1 userInfo:userInfo];
    }
}

@end

@implementation ObjectiveCExceptionThrower

+ (void)raiseTestException {
    [NSException raise:@"DevWisprTestException" format:@"Simulated Objective-C exception"];
}

@end
