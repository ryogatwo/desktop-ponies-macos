#import "SelectionController.h"
#import <CoreFoundation/CoreFoundation.h>
static NSDictionary *Idle(NSString *path) {
 NSData *config=[NSPropertyListSerialization dataWithPropertyList:@{@"module":@{@"relative":path}} format:NSPropertyListBinaryFormat_v1_0 options:0 error:NULL];
 return @{@"Content":@{@"Choices":@[@{@"Configuration":config,@"Provider":@"com.apple.wallpaper.choice.screen-saver"}],@"Shuffle":@"$null"}};
}
static void Check(BOOL condition,NSString *message) {if(!condition){NSLog(@"FAIL: %@",message);exit(1);}}
static void CheckPonyChoices(id node,NSString *uri,NSUInteger *count) {
 if([node isKindOfClass:NSDictionary.class]) {
  NSDictionary *idle=node[@"Idle"];
  if(idle){NSArray *choices=idle[@"Content"][@"Choices"];Check(choices.count==1,@"single saver choice");NSDictionary *config=[NSPropertyListSerialization propertyListWithData:choices[0][@"Configuration"] options:0 format:NULL error:NULL];Check([config[@"module"][@"relative"] isEqual:uri],@"all display/Space choices match installed saver");(*count)++;}
  for(NSString *key in node)if(![key isEqual:@"Idle"]&&![key isEqual:@"Desktop"])CheckPonyChoices(node[key],uri,count);
 }else if([node isKindOfClass:NSArray.class])for(id child in node)CheckPonyChoices(child,uri,count);
}
int main(int argc,char **argv){@autoreleasepool{
 NSString *path=[NSString stringWithUTF8String:argv[1]];
 NSURL *directory=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString]];
 Check([NSFileManager.defaultManager createDirectoryAtURL:directory withIntermediateDirectories:YES attributes:nil error:NULL],@"temporary directory");
 NSDictionary *wallpaper=@{@"Content":@{@"Choices":@[@{@"Provider":@"image",@"Files":@[@"keep-wallpaper"]}],@"Shuffle":@{@"Type":@"afterDuration"}}};
 NSDictionary *hollywood=Idle(@"file:///Users/example/Library/Screen%20Savers/SaveHollywood.saver");
 NSDictionary *fixture=@{@"AllSpacesAndDisplays":@{@"Type":@"desktop",@"Desktop":wallpaper},@"SystemDefault":@{@"Type":@"individual",@"Desktop":wallpaper,@"Idle":hollywood},@"Spaces":@{@"space1":@{@"Default":@{@"Desktop":wallpaper,@"Idle":hollywood},@"Displays":@{@"display1":@{@"Idle":hollywood}}}},@"Displays":@{@"display2":@{@"Desktop":wallpaper,@"Idle":hollywood}}};
 DP18SelectionController *controller=[DP18SelectionController new];controller.storeURL=[directory URLByAppendingPathComponent:@"Index.plist"];controller.preferencesDomain=[@"org.desktopponies.selection-tests." stringByAppendingString:NSUUID.UUID.UUIDString];controller.reloadWallpaper=NO;controller.requiresInstalledSaver=NO;
 Check([fixture writeToURL:controller.storeURL error:NULL],@"fixture saved");Check(!controller.hasSharedPonySelection,@"initial sharing off");
 NSError *error=nil;Check([controller applySharedSelection:YES saverPath:path error:&error],error.localizedDescription?:@"enable sharing");
 Check(controller.hasSharedPonySelection,@"shared pony checkbox reads on");NSDictionary *after=[NSDictionary dictionaryWithContentsOfURL:controller.storeURL];NSUInteger count=0;CheckPonyChoices(after,[NSURL fileURLWithPath:path].absoluteString,&count);Check(count==5,@"shared/default/nested/display choices updated");
 Check([after[@"AllSpacesAndDisplays"][@"Desktop"] isEqual:wallpaper]&&[after[@"SystemDefault"][@"Desktop"] isEqual:wallpaper]&&[after[@"Spaces"][@"space1"][@"Default"][@"Desktop"] isEqual:wallpaper]&&[after[@"Displays"][@"display2"][@"Desktop"] isEqual:wallpaper],@"wallpaper and shuffle preserved");
 NSDictionary *fallback=CFBridgingRelease(CFPreferencesCopyValue(CFSTR("moduleDict"),(__bridge CFStringRef)controller.preferencesDomain,kCFPreferencesCurrentUser,kCFPreferencesCurrentHost));Check([fallback[@"path"] isEqual:path],@"legacy host preference matches");
 Check([controller applySharedSelection:NO saverPath:path error:&error],@"disable sharing");Check(!controller.hasSharedPonySelection,@"shared checkbox reads off");NSDictionary *off=[NSDictionary dictionaryWithContentsOfURL:controller.storeURL];Check([off[@"AllSpacesAndDisplays"][@"Type"] isEqual:@"desktop"],@"desktop sharing kept");Check([off[@"Displays"] isEqual:after[@"Displays"]]&&[off[@"Spaces"] isEqual:after[@"Spaces"]],@"individual selections kept when disabling");
 Check(![controller applySharedSelection:YES saverPath:@"/missing/Desktop Ponies.saver" error:&error],@"missing saver rejected");Check([[NSDictionary dictionaryWithContentsOfURL:controller.storeURL] isEqual:off],@"failed selection does not alter store");
 [@"invalid store" writeToURL:controller.storeURL atomically:YES encoding:NSUTF8StringEncoding error:NULL];NSData *invalid=[NSData dataWithContentsOfURL:controller.storeURL];Check(![controller applySharedSelection:YES saverPath:path error:&error],@"invalid store rejected");Check([[NSData dataWithContentsOfURL:controller.storeURL] isEqual:invalid],@"invalid store not overwritten");
 CFPreferencesSetValue(CFSTR("moduleDict"),NULL,(__bridge CFStringRef)controller.preferencesDomain,kCFPreferencesCurrentUser,kCFPreferencesCurrentHost);CFPreferencesSynchronize((__bridge CFStringRef)controller.preferencesDomain,kCFPreferencesCurrentUser,kCFPreferencesCurrentHost);
 [NSFileManager.defaultManager removeItemAtURL:directory error:NULL];NSLog(@"PASS: all-Spaces selection, legacy fallback, wallpaper preservation, disabling, missing saver, and malformed store. Isolated test settings only.");
}return 0;}
