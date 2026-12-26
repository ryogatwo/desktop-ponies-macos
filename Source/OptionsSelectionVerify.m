#import <Cocoa/Cocoa.h>
#import <ScreenSaver/ScreenSaver.h>
#import "SelectionController.h"
@interface ScreenSaverView (SelectionTests)
- (void)saveOptions:(id)sender;
- (void)cancelOptions:(id)sender;
@end
static void Check(BOOL ok,NSString *message){if(!ok){NSLog(@"FAIL: %@",message);exit(1);}}
int main(int argc,char **argv){@autoreleasepool{
 [NSApplication sharedApplication];NSApp.appearance=[NSAppearance appearanceNamed:NSAppearanceNameAqua];
 NSBundle *bundle=[NSBundle bundleWithPath:[NSString stringWithUTF8String:argv[1]]];Check([bundle load],@"bundle loaded");
 ScreenSaverView *view=[[[bundle principalClass] alloc]initWithFrame:NSMakeRect(0,0,1440,900) isPreview:NO];
 NSString *domain=[@"org.desktopponies.options-selection-tests." stringByAppendingString:NSUUID.UUID.UUIDString];
 ScreenSaverDefaults *prefs=[ScreenSaverDefaults defaultsForModuleWithName:domain];[prefs registerDefaults:@{@"cast":@0,@"count":@6,@"scale":@2,@"background":@0}];[view setValue:prefs forKey:@"settings"];
 id controller=[view valueForKey:@"selectionController"];NSString *root=[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];[NSFileManager.defaultManager createDirectoryAtPath:root withIntermediateDirectories:YES attributes:nil error:NULL];
 NSURL *storeURL=[NSURL fileURLWithPath:[root stringByAppendingPathComponent:@"Index.plist"]];NSDictionary *wallpaper=@{@"Content":@{@"Choices":@[@"preserve"]}};
 NSDictionary *initial=@{@"SystemDefault":@{@"Type":@"individual",@"Desktop":wallpaper},@"AllSpacesAndDisplays":@{@"Type":@"desktop",@"Desktop":wallpaper}};Check([initial writeToURL:storeURL error:NULL],@"fixture saved");
 [controller setValue:storeURL forKey:@"storeURL"];[controller setValue:[domain stringByAppendingString:@".host"] forKey:@"preferencesDomain"];[controller setValue:@NO forKey:@"reloadWallpaper"];[controller setValue:@NO forKey:@"requiresInstalledSaver"];
 NSWindow *sheet=view.configureSheet;NSButton *checkbox=[view valueForKey:@"allSpacesButton"];
 Check(checkbox.enabled&&checkbox.state==NSControlStateValueOff,@"checkbox initially off and editable");
 checkbox.state=NSControlStateValueOn;[view cancelOptions:nil];sheet=view.configureSheet;
 Check(checkbox.state==NSControlStateValueOff,@"Cancel discards checkbox edits");Check([[NSDictionary dictionaryWithContentsOfURL:storeURL]isEqual:initial],@"Cancel does not change system selection");
 checkbox.state=NSControlStateValueOn;[view saveOptions:nil];Check([controller hasSharedPonySelection],@"Apply enables shared selection");sheet=view.configureSheet;Check(checkbox.state==NSControlStateValueOn,@"reopening reflects actual system selection");
 if(argc>2){[sheet.contentView layoutSubtreeIfNeeded];NSBitmapImageRep *rep=[sheet.contentView bitmapImageRepForCachingDisplayInRect:sheet.contentView.bounds];[sheet.contentView cacheDisplayInRect:sheet.contentView.bounds toBitmapImageRep:rep];[[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}]writeToFile:[NSString stringWithUTF8String:argv[2]] atomically:YES];}
 checkbox.state=NSControlStateValueOff;[view saveOptions:nil];Check(![controller hasSharedPonySelection],@"Apply disables shared selection");Check([[NSDictionary dictionaryWithContentsOfURL:storeURL][@"AllSpacesAndDisplays"][@"Desktop"]isEqual:wallpaper],@"wallpaper preserved");
 [prefs removePersistentDomainForName:domain];[prefs synchronize];NSString *hostDomain=[domain stringByAppendingString:@".host"];CFPreferencesSetValue(CFSTR("moduleDict"),NULL,(__bridge CFStringRef)hostDomain,kCFPreferencesCurrentUser,kCFPreferencesCurrentHost);CFPreferencesSynchronize((__bridge CFStringRef)hostDomain,kCFPreferencesCurrentUser,kCFPreferencesCurrentHost);
 [NSFileManager.defaultManager removeItemAtPath:root error:NULL];NSLog(@"PASS: screensaver Options checkbox Apply/on/off, Cancel, reopening, and wallpaper preservation. Real system settings untouched.");
}return 0;}
