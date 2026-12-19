#import "GarminWatch.h"
#import <ConnectIQ/ConnectIQ.h>

// The watch app's id, from garmin-app/manifest.xml.
static NSString *const kWatchAppId = @"6f0a3c1e-52b7-4d7e-9c41-b5e0a2d8f317";
static NSString *const kSavedKey = @"garminWatches";

@interface GarminWatch () <IQDeviceEventDelegate>
@property (nonatomic) BOOL started;
@property (nonatomic, strong) NSMutableArray<IQDevice *> *devices;
@end

@implementation GarminWatch

+ (instancetype)shared {
  static GarminWatch *one;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    one = [[GarminWatch alloc] init];
    one.devices = [NSMutableArray array];
  });
  return one;
}

+ (NSString *)urlScheme {
  return @"breathestrong-ciq";
}

- (BOOL)hasWatch {
  NSArray *saved = [[NSUserDefaults standardUserDefaults] arrayForKey:kSavedKey];
  return saved.count > 0;
}

// Starts Garmin's software and re-registers the watches chosen earlier.
- (void)start {
  if (self.started) return;
  self.started = YES;
  [[ConnectIQ sharedInstance] initializeWithUrlScheme:GarminWatch.urlScheme uiOverrideDelegate:nil];
  NSArray *saved = [[NSUserDefaults standardUserDefaults] arrayForKey:kSavedKey];
  for (NSDictionary *d in saved) {
    if (![d isKindOfClass:[NSDictionary class]]) continue;
    NSUUID *uuid = [[NSUUID alloc] initWithUUIDString:d[@"id"] ?: @""];
    if (uuid == nil) continue;
    IQDevice *device = [IQDevice deviceWithId:uuid modelName:d[@"model"] ?: @"" friendlyName:d[@"name"] ?: @""];
    if (device == nil) continue;
    [self.devices addObject:device];
    [[ConnectIQ sharedInstance] registerForDeviceEvents:device delegate:self];
  }
}

- (void)chooseWatch {
  [self start];
  [[ConnectIQ sharedInstance] showConnectIQDeviceSelection];
}

- (NSInteger)handleURL:(NSURL *)url {
  if (![url.scheme isEqualToString:GarminWatch.urlScheme]) return -1;
  [self start];
  NSArray *chosen = [[ConnectIQ sharedInstance] parseDeviceSelectionResponseFromURL:url];
  if (chosen == nil) return 0;
  [[ConnectIQ sharedInstance] unregisterForAllDeviceEvents:self];
  [self.devices removeAllObjects];
  NSMutableArray *save = [NSMutableArray array];
  for (id item in chosen) {
    if (![item isKindOfClass:[IQDevice class]]) continue;
    IQDevice *device = item;
    [self.devices addObject:device];
    [[ConnectIQ sharedInstance] registerForDeviceEvents:device delegate:self];
    [save addObject:@{
      @"id": device.uuid.UUIDString ?: @"",
      @"model": device.modelName ?: @"",
      @"name": device.friendlyName ?: @""
    }];
  }
  [[NSUserDefaults standardUserDefaults] setObject:save forKey:kSavedKey];
  return (NSInteger)self.devices.count;
}

- (void)openApp:(void (^)(NSString *))done {
  if (![self hasWatch]) {
    done(@"nowatch");
    return;
  }
  [self start];
  [self openAppTry:0 done:done];
}

// Bluetooth takes a moment to find the watch after the app starts, so look
// for a connected watch a few times before giving up.
- (void)openAppTry:(NSInteger)attempt done:(void (^)(NSString *))done {
  IQDevice *ready = nil;
  for (IQDevice *device in self.devices) {
    if ([[ConnectIQ sharedInstance] getDeviceStatus:device] == IQDeviceStatus_Connected) {
      ready = device;
      break;
    }
  }
  if (ready == nil) {
    if (attempt >= 5) {
      done(@"away");
      return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
      [self openAppTry:attempt + 1 done:done];
    });
    return;
  }
  NSUUID *appId = [[NSUUID alloc] initWithUUIDString:kWatchAppId];
  IQApp *app = [IQApp appWithUUID:appId storeUuid:appId device:ready];
  [[ConnectIQ sharedInstance] openAppRequest:app completion:^(IQSendMessageResult result) {
    NSString *answer = @"failed";
    if (result == IQSendMessageResult_Success) answer = @"asked";
    if (result == IQSendMessageResult_Failure_AppAlreadyRunning) answer = @"running";
    dispatch_async(dispatch_get_main_queue(), ^{
      done(answer);
    });
  }];
}

#pragma mark - IQDeviceEventDelegate

- (void)deviceStatusChanged:(IQDevice *)device status:(IQDeviceStatus)status {
}

@end
