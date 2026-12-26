#import <Cocoa/Cocoa.h>
@interface DP18SelectionController : NSObject
@property NSURL *storeURL;
@property NSString *preferencesDomain;
@property BOOL reloadWallpaper;
@property BOOL requiresInstalledSaver;
- (BOOL)hasSharedPonySelection;
- (BOOL)canSelectSaver:(NSString *)saverPath;
- (BOOL)applySharedSelection:(BOOL)enabled saverPath:(NSString *)saverPath error:(NSError **)error;
@end
