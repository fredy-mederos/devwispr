//
//  ObjectiveCExceptionCatcher.h
//  DevWispr
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (^DVWNoEscapeBlock)(void);

@interface ObjectiveCExceptionCatcher : NSObject

+ (nullable NSError *)catchException:(NS_NOESCAPE DVWNoEscapeBlock)block;

@end

@interface ObjectiveCExceptionThrower : NSObject

+ (void)raiseTestException;

@end

NS_ASSUME_NONNULL_END
