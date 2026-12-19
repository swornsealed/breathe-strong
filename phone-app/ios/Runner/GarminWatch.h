#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Asks a Garmin watch to open the Breathe Strong watch app, using Garmin's
/// Connect IQ software. Nothing here starts (and iOS does not ask for
/// Bluetooth) until he has chosen a watch.
@interface GarminWatch : NSObject

+ (instancetype)shared NS_SWIFT_NAME(shared());

/// The link Garmin Connect uses to hand the chosen watch back to this app.
@property (class, nonatomic, readonly) NSString *urlScheme;

/// True once a watch has been chosen on this phone.
- (BOOL)hasWatch NS_SWIFT_NAME(hasWatch());

/// Opens Garmin Connect so he can choose which watch this app may talk to.
- (void)chooseWatch NS_SWIFT_NAME(chooseWatch());

/// Garmin Connect's reply. Returns the number of watches chosen, or -1 if
/// the link was not Garmin's.
- (NSInteger)handleURL:(NSURL *)url NS_SWIFT_NAME(handle(url:));

/// Asks the watch to show "Open Breathe Strong?". The reply is one of
/// "asked", "running", "nowatch", "away" or "failed".
- (void)openApp:(void (^)(NSString *result))done NS_SWIFT_NAME(openApp(done:));

@end

NS_ASSUME_NONNULL_END
