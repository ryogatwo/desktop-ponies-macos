#import "SelectionController.h"
#import <CoreFoundation/CoreFoundation.h>

static NSError *DPSelectionError(NSString *message) {
    return [NSError errorWithDomain:@"org.desktopponies.selection" code:1 userInfo:@{NSLocalizedDescriptionKey:message}];
}
static NSString *DPModulePath(NSDictionary *idle) {
    NSArray *choices=idle[@"Content"][@"Choices"];
    if (![choices isKindOfClass:NSArray.class] || choices.count!=1) return nil;
    if (![choices.firstObject isKindOfClass:NSDictionary.class]) return nil;
    NSData *config=choices.firstObject[@"Configuration"];
    if (![config isKindOfClass:NSData.class]) return nil;
    NSDictionary *decoded=[NSPropertyListSerialization propertyListWithData:config options:0 format:NULL error:NULL];
    if (![decoded isKindOfClass:NSDictionary.class] || ![decoded[@"module"] isKindOfClass:NSDictionary.class]) return nil;
    id path=decoded[@"module"][@"relative"];
    return [path isKindOfClass:NSString.class]?path:nil;
}
static void DPReplaceIdle(id node, NSDictionary *idle) {
    if ([node isKindOfClass:NSMutableDictionary.class]) {
        if (node[@"Idle"]) node[@"Idle"]=[idle mutableCopy];
        for (NSString *key in [node allKeys]) if (![key isEqual:@"Desktop"] && ![key isEqual:@"Idle"]) DPReplaceIdle(node[key],idle);
    } else if ([node isKindOfClass:NSMutableArray.class]) for (id child in node) DPReplaceIdle(child,idle);
}
@implementation DP18SelectionController
- (instancetype)init {
    if ((self=[super init])) {
        self.storeURL=[NSURL fileURLWithPath:[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/com.apple.wallpaper/Store/Index.plist"]];
        self.preferencesDomain=@"com.apple.screensaver";self.reloadWallpaper=YES;self.requiresInstalledSaver=YES;
    }return self;
}
- (BOOL)hasSharedPonySelection {
    NSDictionary *store=[NSDictionary dictionaryWithContentsOfURL:self.storeURL];
    NSString *path=DPModulePath(store[@"AllSpacesAndDisplays"][@"Idle"]);
    NSString *name=[NSURL URLWithString:path?:@""].lastPathComponent;
    return [name hasPrefix:@"Desktop Ponies"] && [name.pathExtension isEqual:@"saver"];
}
- (BOOL)canSelectSaver:(NSString *)saverPath {
    if (![NSFileManager.defaultManager fileExistsAtPath:[saverPath stringByAppendingPathComponent:@"Contents/MacOS/DesktopPonies"]]) return NO;
    if (!self.requiresInstalledSaver) return YES;
    NSString *parent=saverPath.stringByDeletingLastPathComponent.stringByStandardizingPath;
    return [parent isEqual:[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Screen Savers"]] || [parent isEqual:@"/Library/Screen Savers"];
}
- (BOOL)applySharedSelection:(BOOL)enabled saverPath:(NSString *)saverPath error:(NSError **)error {
    if (enabled && ![self canSelectSaver:saverPath]) { if (error) *error=DPSelectionError(@"Install this version of Desktop Ponies before selecting it for all Spaces and displays.");return NO; }
    NSData *original=[NSData dataWithContentsOfURL:self.storeURL options:0 error:error];if (!original) return NO;
    NSMutableDictionary *store=[NSPropertyListSerialization propertyListWithData:original options:NSPropertyListMutableContainersAndLeaves format:NULL error:error];
    if (![store isKindOfClass:NSMutableDictionary.class] || ![store[@"SystemDefault"] isKindOfClass:NSDictionary.class]) {
        if (error) *error=DPSelectionError(@"macOS’s screensaver configuration could not be recognized. Select Desktop Ponies in System Settings first.");return NO;
    }
    if (enabled) {
        NSData *config=[NSPropertyListSerialization dataWithPropertyList:@{@"module":@{@"relative":[NSURL fileURLWithPath:saverPath].absoluteString}} format:NSPropertyListBinaryFormat_v1_0 options:0 error:error];if (!config)return NO;
        NSDictionary *idle=@{@"LastSet":NSDate.date,@"LastUse":NSDate.date,@"Content":@{@"Choices":@[@{@"Provider":@"com.apple.wallpaper.choice.screen-saver",@"Files":@[],@"Configuration":config}],@"Shuffle":@"$null"}};
        DPReplaceIdle(store,idle);
        NSMutableDictionary *shared=[store[@"AllSpacesAndDisplays"] mutableCopy]?:[NSMutableDictionary dictionary];
        shared[@"Idle"]=[idle mutableCopy];shared[@"Type"]=@"individual";store[@"AllSpacesAndDisplays"]=shared;
        store[@"SystemDefault"][@"Idle"]=[idle mutableCopy];
    } else {
        NSMutableDictionary *shared=store[@"AllSpacesAndDisplays"];
        [shared removeObjectForKey:@"Idle"];
        if (shared[@"Desktop"]) shared[@"Type"]=@"desktop";else [store removeObjectForKey:@"AllSpacesAndDisplays"];
    }
    NSData *updated=[NSPropertyListSerialization dataWithPropertyList:store format:NSPropertyListBinaryFormat_v1_0 options:0 error:error];if (!updated)return NO;
    NSURL *backupURL=[self.storeURL.URLByDeletingLastPathComponent URLByAppendingPathComponent:@"DesktopPonies-SettingsBackup.plist"];
    // Keep a recovery copy before changing only the screensaver portions of the store.
    if (![original writeToURL:backupURL options:NSDataWritingAtomic error:error])return NO;
    if (![[NSData dataWithContentsOfURL:self.storeURL] isEqual:original]) { if(error)*error=DPSelectionError(@"Screen Saver settings changed while applying. Please try Apply again.");return NO; }
    if (![updated writeToURL:self.storeURL options:NSDataWritingAtomic error:error])return NO;
    if (enabled) {
        CFStringRef domain=(__bridge CFStringRef)self.preferencesDomain;
        CFPropertyListRef previous=CFPreferencesCopyValue(CFSTR("moduleDict"),domain,kCFPreferencesCurrentUser,kCFPreferencesCurrentHost);
        NSDictionary *module=@{@"moduleName":saverPath.lastPathComponent.stringByDeletingPathExtension,@"path":saverPath,@"type":@0};
        CFPreferencesSetValue(CFSTR("moduleDict"),(__bridge CFPropertyListRef)module,domain,kCFPreferencesCurrentUser,kCFPreferencesCurrentHost);
        BOOL saved=CFPreferencesSynchronize(domain,kCFPreferencesCurrentUser,kCFPreferencesCurrentHost);
        if (!saved) {
            [original writeToURL:self.storeURL options:NSDataWritingAtomic error:NULL];
            CFPreferencesSetValue(CFSTR("moduleDict"),previous,domain,kCFPreferencesCurrentUser,kCFPreferencesCurrentHost);
            CFPreferencesSynchronize(domain,kCFPreferencesCurrentUser,kCFPreferencesCurrentHost);
            if(previous)CFRelease(previous);if(error)*error=DPSelectionError(@"macOS could not save the screensaver choice. Please select it in System Settings and try again.");return NO;
        }
        if(previous)CFRelease(previous);
    }
    if (self.reloadWallpaper) dispatch_async(dispatch_get_main_queue(),^{
        for (NSRunningApplication *app in [NSRunningApplication runningApplicationsWithBundleIdentifier:@"com.apple.wallpaper.agent"]) [app terminate];
    });
    return YES;
}
@end
