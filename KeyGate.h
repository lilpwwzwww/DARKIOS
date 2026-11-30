#pragma once
#import <Foundation/Foundation.h>
#import <dispatch/dispatch.h>

static NSString *const kKeyAuthSuccessNotification = @"KeyAuthSuccessNotification";
static NSString *const kKeyAuthVerifiedPrefKey      = @"ESP_Key_Verified_v1";

static inline BOOL IsKeyAuthenticated(void) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    return defaults ? [defaults boolForKey:kKeyAuthVerifiedPrefKey] : NO;
}

static inline void SetKeyAuthenticated(BOOL authenticated) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (!defaults) {
        return;
    }

    BOOL previous = [defaults boolForKey:kKeyAuthVerifiedPrefKey];
    [defaults setBool:authenticated forKey:kKeyAuthVerifiedPrefKey];
    [defaults synchronize];

    if (authenticated && !previous) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [[NSNotificationCenter defaultCenter] postNotificationName:kKeyAuthSuccessNotification
                                                                object:nil];
        });
    }
}
