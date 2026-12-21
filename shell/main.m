// main.m — Entry point for the music player iOS native shell.
// No Storyboard, no UIScene lifecycle; UIApplicationMain picks up AppDelegate.

#import <UIKit/UIKit.h>
#import "AppDelegate.h"

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class]));
    }
}
