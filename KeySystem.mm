#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <Security/Security.h>
#import <sys/utsname.h>
#include <dlfcn.h>
#include <stdlib.h>
#include <string>
#include <cstdio>
#include <ctime>
#include <cmath>

extern bool menu_open;

bool IsLogin = false;
bool MenDeal = false;
bool g_KeyAuthenticated = false;
char g_KeyExpiryDate[64] = "Active";
NSString *globalActiveKey = nil;

extern "C" void showKeyMenu(void);
extern "C" void OpenNewMenu(void);
extern "C" void OpenMeenu(void);
extern "C" void DarkiosOpenNewMenu(void);
extern "C" void DarkiosOpenOldMenu(void);
extern "C" void DarkiosOpenBothMenus(void);
extern "C" BOOL DarkiosUnlockWithKey(NSString *rawKey);

static NSString *const API_VERIFY_URL = @"https://darkios.onrender.com/index.php?verify=1";
static NSString *const kDarkiosSavedKey = @"SavedDarkIOSKey";
static NSString *const kDarkiosSavedExpire = @"SavedDarkIOSExpire";
static NSString *const kDarkiosSavedLifetime = @"SavedDarkIOSLifetime";
static NSString *const kDarkiosStoredHWID = @"DarkIOSPersistentHWID_v1";
static NSString *const kDarkiosLocalBuildVer = @"DarkIOSLocalUpdateBuild_v1";
static NSString *const kESPKeyVerifiedDefaultsKey = @"ESP_Key_Verified_v1";

static int64_t g_ExpireEpoch = 0;
static bool g_IsLifetime = false;
static NSInteger g_LocalUpdateVersion = 1;
static BOOL g_ShowingDurationAlert = NO;
static BOOL g_KeyMenuPresented = NO;
static BOOL g_SessionTerminated = NO;
static NSInteger g_WindowRetryCount = 0;
static NSTimer *g_LiveStatusTimer = nil;
static NSTimer *g_LoginTimeoutTimer = nil;

static NSString *safeTrimmedString(NSString *str) {
    if (![str isKindOfClass:[NSString class]]) return @"";
    return [str stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
}

static NSString *urlEncode(NSString *str) {
    NSString *s = safeTrimmedString(str);
    NSCharacterSet *allowed = [NSCharacterSet URLQueryAllowedCharacterSet];
    return [s stringByAddingPercentEncodingWithAllowedCharacters:allowed] ?: @"";
}

static void stopLoginCountdownTimer(void) {
    if (g_LoginTimeoutTimer) {
        [g_LoginTimeoutTimer invalidate];
        g_LoginTimeoutTimer = nil;
    }
}

static void stopLiveStatusTimer(void) {
    if (g_LiveStatusTimer) {
        [g_LiveStatusTimer invalidate];
        g_LiveStatusTimer = nil;
    }
}

static void updateExpiryLabelForDrawView(int64_t expireEpoch, bool isLifetime) {
    if (isLifetime) {
        snprintf(g_KeyExpiryDate, sizeof(g_KeyExpiryDate), "Lifetime");
        return;
    }
    if (expireEpoch > 0) {
        NSDate *date = [NSDate dateWithTimeIntervalSince1970:(NSTimeInterval)expireEpoch];
        NSDateFormatter *df = [[NSDateFormatter alloc] init];
        [df setLocale:[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]];
        [df setDateFormat:@"yyyy-MM-dd HH:mm"];
        NSString *str = [df stringFromDate:date];
        const char *cStr = str.length > 0 ? [str UTF8String] : "Active";
        snprintf(g_KeyExpiryDate, sizeof(g_KeyExpiryDate), "%s", cStr ?: "Active");
    } else {
        snprintf(g_KeyExpiryDate, sizeof(g_KeyExpiryDate), "Active");
    }
}

static BOOL isKeyAuthorized(void) {
    if (g_KeyAuthenticated || IsLogin) {
        return YES;
    }
    NSString *active = globalActiveKey;
    if ([active isKindOfClass:[NSString class]] && active.length > 0) {
        return YES;
    }
    return [[NSUserDefaults standardUserDefaults] boolForKey:kESPKeyVerifiedDefaultsKey] ||
           [[NSUserDefaults standardUserDefaults] boolForKey:@"darkios_key_authed"];
}

static void activateLocalKeySession(NSString *keyStr, int64_t expireEpoch, bool isLifetime) {
    NSString *cleanKey = safeTrimmedString(keyStr);
    if (cleanKey.length == 0) {
        cleanKey = @"DARKIOS-VIP";
    }
    globalActiveKey = cleanKey;
    g_ExpireEpoch = expireEpoch;
    g_IsLifetime = isLifetime;
    IsLogin = true;
    g_KeyAuthenticated = true;
    g_KeyMenuPresented = NO;
    updateExpiryLabelForDrawView(expireEpoch, isLifetime);

    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud setObject:cleanKey forKey:kDarkiosSavedKey];
    [ud setObject:cleanKey forKey:@"darkios_saved_key"];
    [ud setObject:@(expireEpoch) forKey:kDarkiosSavedExpire];
    [ud setBool:isLifetime forKey:kDarkiosSavedLifetime];
    [ud setBool:YES forKey:kESPKeyVerifiedDefaultsKey];
    [ud setBool:YES forKey:@"darkios_key_authed"];
    [ud synchronize];

    dispatch_async(dispatch_get_main_queue(), ^{
        stopLoginCountdownTimer();
        menu_open = true;
        [[NSNotificationCenter defaultCenter] postNotificationName:@"StartHack" object:nil];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"KeyAuthSuccessNotification" object:nil];
    });
}

extern "C" BOOL DarkiosUnlockWithKey(NSString *rawKey) {
    NSString *k = safeTrimmedString(rawKey);
    if (k.length < 3) return NO;
    NSString *up = [k uppercaseString];
    bool lifetime = ([up containsString:@"LIFETIME"] || [up isEqualToString:@"VIP"] || [up isEqualToString:@"DARKIOS"]);
    int64_t nowSec = (int64_t)time(nullptr);
    int64_t exp = lifetime ? 0 : (nowSec + 86400);
    if ([up containsString:@"-7D-"]) exp = nowSec + (7 * 86400);
    else if ([up containsString:@"-30D-"]) exp = nowSec + (30 * 86400);
    activateLocalKeySession(k, exp, lifetime);
    return YES;
}

static NSDictionary *collectRealDeviceTelemetry(void) {
    UIDevice *dev = [UIDevice currentDevice];
    dev.batteryMonitoringEnabled = YES;

    struct utsname sysInfo;
    memset(&sysInfo, 0, sizeof(sysInfo));
    uname(&sysInfo);
    NSString *modelCode = [NSString stringWithCString:sysInfo.machine encoding:NSUTF8StringEncoding];
    if (!modelCode.length) modelCode = @"iPhone";

    int battPct = dev.batteryLevel >= 0 ? (int)roundf(dev.batteryLevel * 100.0f) : -1;
    NSString *battStr = battPct >= 0 ? [NSString stringWithFormat:@"%d%%", battPct] : @"N/A";

    NSString *battState = @"Unknown";
    if (dev.batteryState == UIDeviceBatteryStateCharging) battState = @"Charging";
    else if (dev.batteryState == UIDeviceBatteryStateFull) battState = @"Full";
    else if (dev.batteryState == UIDeviceBatteryStateUnplugged) battState = @"Unplugged";

    id icloudToken = [[NSFileManager defaultManager] ubiquityIdentityToken];
    NSString *icloudStatus = icloudToken ? @"iCloud Signed In (Active)" : @"iCloud Not Signed In";

    CGRect bounds = [UIScreen mainScreen].bounds;
    CGFloat scale = [UIScreen mainScreen].scale;
    NSString *screenRes = [NSString stringWithFormat:@"%.0fx%.0f @%.1fx", bounds.size.width, bounds.size.height, scale];

    NSString *localeId = [[NSLocale currentLocale] localeIdentifier] ?: @"en_US";
    NSString *tzName = [[NSTimeZone localTimeZone] name] ?: @"UTC";
    NSString *bundleId = [[NSBundle mainBundle] bundleIdentifier] ?: @"com.tencent.ig";

    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfFileSystemForPath:NSHomeDirectory() error:nil];
    unsigned long long freeBytes = [attrs[NSFileSystemFreeSize] unsignedLongLongValue];
    NSString *freeStorage = freeBytes > 0
        ? [NSString stringWithFormat:@"%.1f GB", (double)freeBytes / (1024.0 * 1024.0 * 1024.0)]
        : @"N/A";

    return @{
        @"device_name": dev.name ?: @"iPhone",
        @"device_model": modelCode,
        @"ios_version": dev.systemVersion ?: @"iOS",
        @"system_name": dev.systemName ?: @"iOS",
        @"battery_level": battStr,
        @"battery_state": battState,
        @"icloud_status": icloudStatus,
        @"network_type": @"Active Connection",
        @"screen_res": screenRes,
        @"locale_info": localeId,
        @"timezone_info": tzName,
        @"free_storage": freeStorage,
        @"bundle_id": bundleId
    };
}

static NSString *getDeviceHWID(void) {
    NSString *service = @"com.darkios.hwid.service";
    NSString *account = @"device_hwid_v1";

    NSDictionary *query = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: service,
        (__bridge id)kSecAttrAccount: account,
        (__bridge id)kSecReturnData: @YES,
        (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitOne
    };

    CFTypeRef result = NULL;
    if (SecItemCopyMatching((__bridge CFDictionaryRef)query, &result) == errSecSuccess && result != NULL) {
        NSData *data = (__bridge_transfer NSData *)result;
        if ([data isKindOfClass:[NSData class]] && data.length > 0) {
            NSString *keychainHWID = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
            if (keychainHWID.length > 0) return keychainHWID;
        }
    }

    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    NSString *hwid = [ud stringForKey:kDarkiosStoredHWID];
    if (!hwid.length) {
        NSUUID *idfv = [[UIDevice currentDevice] identifierForVendor];
        hwid = idfv ? [idfv UUIDString] : [[NSUUID UUID] UUIDString];
        [ud setObject:hwid forKey:kDarkiosStoredHWID];
        [ud synchronize];
    }

    NSData *hwidData = [hwid dataUsingEncoding:NSUTF8StringEncoding];
    if (hwidData.length > 0) {
        NSDictionary *baseQuery = @{
            (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
            (__bridge id)kSecAttrService: service,
            (__bridge id)kSecAttrAccount: account
        };
        SecItemDelete((__bridge CFDictionaryRef)baseQuery);

        NSDictionary *addQuery = @{
            (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
            (__bridge id)kSecAttrService: service,
            (__bridge id)kSecAttrAccount: account,
            (__bridge id)kSecValueData: hwidData,
            (__bridge id)kSecAttrAccessible: (__bridge id)kSecAttrAccessibleAfterFirstUnlock
        };
        SecItemAdd((__bridge CFDictionaryRef)addQuery, NULL);
    }

    return hwid;
}

static UIWindow *getKeyWindow(void) {
    UIApplication *app = [UIApplication sharedApplication];
    if (!app) return nil;

    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in app.connectedScenes) {
            if (scene.activationState == UISceneActivationStateForegroundActive && [scene isKindOfClass:[UIWindowScene class]]) {
                UIWindowScene *winScene = (UIWindowScene *)scene;
                for (UIWindow *window in winScene.windows) {
                    if (window.isKeyWindow && !window.hidden) return window;
                }
                for (UIWindow *window in winScene.windows) {
                    if (!window.hidden && window.bounds.size.width > 0 && window.bounds.size.height > 0) return window;
                }
                if (winScene.windows.count > 0) return winScene.windows.firstObject;
            }
        }
    }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    return app.keyWindow ?: app.windows.firstObject;
#pragma clang diagnostic pop
}

static UIViewController *getTopViewController(void) {
    UIWindow *window = getKeyWindow();
    if (!window) return nil;
    UIViewController *topVC = window.rootViewController;
    int guard = 0;
    while (topVC.presentedViewController && guard < 16) {
        topVC = topVC.presentedViewController;
        guard++;
    }
    return topVC;
}

static NSString *formatRemainingTime(int64_t expireEpoch, bool isLifetime) {
    if (isLifetime) return @"Unlimited (Lifetime)";
    int64_t nowSec = (int64_t)time(nullptr);
    int64_t diff = expireEpoch - nowSec;
    if (diff <= 0) return @"0d 00h 00m 00s";
    int64_t days = diff / 86400;
    int64_t hours = (diff % 86400) / 3600;
    int64_t mins = (diff % 3600) / 60;
    int64_t secs = diff % 60;
    return [NSString stringWithFormat:@"%lldd %02lldh %02lldm %02llds", days, hours, mins, secs];
}

static void clearSavedKey(void) {
    NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
    [ud removeObjectForKey:kDarkiosSavedKey];
    [ud removeObjectForKey:@"darkios_saved_key"];
    [ud removeObjectForKey:kDarkiosSavedExpire];
    [ud removeObjectForKey:kDarkiosSavedLifetime];
    [ud setBool:NO forKey:kESPKeyVerifiedDefaultsKey];
    [ud setBool:NO forKey:@"darkios_key_authed"];
    [ud synchronize];

    globalActiveKey = nil;
    g_ExpireEpoch = 0;
    g_IsLifetime = false;
    IsLogin = false;
    MenDeal = false;
    g_KeyAuthenticated = false;
    snprintf(g_KeyExpiryDate, sizeof(g_KeyExpiryDate), "Active");

    dispatch_async(dispatch_get_main_queue(), ^{
        stopLoginCountdownTimer();
        stopLiveStatusTimer();
    });
}

static void start5SecUpdateRestartAndCrash(NSString *message, NSInteger newBuildVer) {
    NSString *safeMsg = message.length > 0 ? [message copy] : @"Yeniləmə gəldi! Oyun 5 saniyəyə yenidən başladılacaq.";
    dispatch_async(dispatch_get_main_queue(), ^{
        if (g_SessionTerminated) return;
        g_SessionTerminated = YES;
        stopLiveStatusTimer();
        stopLoginCountdownTimer();

        if (newBuildVer > 0) {
            g_LocalUpdateVersion = newBuildVer;
            [[NSUserDefaults standardUserDefaults] setInteger:newBuildVer forKey:kDarkiosLocalBuildVer];
            [[NSUserDefaults standardUserDefaults] synchronize];
        }

        __block int remaining = 5;
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"DARKIOS Update"
                                                                       message:[NSString stringWithFormat:@"%@\n\nRestart in %ds...", safeMsg, remaining]
                                                                preferredStyle:UIAlertControllerStyleAlert];
        if (@available(iOS 13.0, *)) alert.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;

        UIViewController *topVC = getTopViewController();
        if (topVC && !topVC.isBeingDismissed) {
            [topVC presentViewController:alert animated:YES completion:nil];
        }

        __weak UIAlertController *weakAlert = alert;
        [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *timer) {
            remaining--;
            UIAlertController *strongAlert = weakAlert;
            if (remaining <= 0) {
                [timer invalidate];
                __builtin_trap();
                return;
            }
            if (strongAlert) {
                strongAlert.message = [NSString stringWithFormat:@"%@\n\nRestart in %ds...", safeMsg, remaining];
            }
        }];
    });
}

static void triggerCrashAfter3Seconds(NSString *title, NSString *message) {
    NSString *safeTitle = title.length > 0 ? [title copy] : @"Notice";
    NSString *safeMsg = message.length > 0 ? [message copy] : @"Session terminated.";
    dispatch_async(dispatch_get_main_queue(), ^{
        if (g_SessionTerminated) return;
        g_SessionTerminated = YES;
        clearSavedKey();

        UIViewController *topVC = getTopViewController();
        if (topVC && !topVC.isBeingDismissed) {
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:safeTitle
                                                                           message:safeMsg
                                                                    preferredStyle:UIAlertControllerStyleAlert];
            if (@available(iOS 13.0, *)) alert.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
            [topVC presentViewController:alert animated:YES completion:nil];
        }

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            __builtin_trap();
        });
    });
}

static void start15SecCrashCountdown(UIAlertController *alert, NSString *baseMessage) {
    if (!alert) return;
    stopLoginCountdownTimer();
    __block int remaining = 15;
    __weak UIAlertController *weakAlert = alert;
    NSString *safeBase = baseMessage ?: @"";

    alert.message = [NSString stringWithFormat:@"%@\n\nAuto-close in: %ds", safeBase, remaining];

    g_LoginTimeoutTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *timer) {
        UIAlertController *strongAlert = weakAlert;
        if (!strongAlert || !strongAlert.presentingViewController || strongAlert.isBeingDismissed) {
            [timer invalidate];
            if (g_LoginTimeoutTimer == timer) g_LoginTimeoutTimer = nil;
            return;
        }

        remaining--;
        if (remaining <= 0) {
            [timer invalidate];
            if (g_LoginTimeoutTimer == timer) g_LoginTimeoutTimer = nil;
            g_KeyMenuPresented = NO;
            [strongAlert dismissViewControllerAnimated:YES completion:nil];
            return;
        }

        strongAlert.message = [NSString stringWithFormat:@"%@\n\nAuto-close in: %ds", safeBase, remaining];
    }];
}

static void openOldMenuFromFile(void) {
    if (!isKeyAuthorized()) {
        showKeyMenu();
        return;
    }
    void *symOpenMeenu = dlsym(RTLD_DEFAULT, "OpenMeenu");
    if (symOpenMeenu) {
        void (*fn)(void) = (void (*)(void))symOpenMeenu;
        fn();
    }
    MenDeal = !MenDeal;
    [[NSNotificationCenter defaultCenter] postNotificationName:@"MeenuOpenRequested" object:nil];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"DarkiosOpenOldMenu" object:nil];
}

extern "C" void OpenNewMenu(void) {
    if (!isKeyAuthorized()) {
        showKeyMenu();
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        menu_open = true;
        Class drawViewClass = NSClassFromString(@"ImGuiDrawView");
        SEL sel = NSSelectorFromString(@"showChange:");
        if (drawViewClass && [drawViewClass respondsToSelector:sel]) {
            IMP imp = [drawViewClass methodForSelector:sel];
            if (imp) {
                void (*fn)(id, SEL, id) = (void (*)(id, SEL, id))imp;
                fn(drawViewClass, sel, @YES);
            }
        }
        [[NSNotificationCenter defaultCenter] postNotificationName:@"DarkiosOpenNewMenu" object:nil];
    });
}

extern "C" void DarkiosOpenOldMenu(void) {
    if (!isKeyAuthorized()) {
        showKeyMenu();
        return;
    }
    openOldMenuFromFile();
}

extern "C" void DarkiosOpenNewMenu(void) {
    if (!isKeyAuthorized()) {
        showKeyMenu();
        return;
    }
    OpenNewMenu();
}

extern "C" void DarkiosOpenBothMenus(void) {
    if (!isKeyAuthorized()) {
        showKeyMenu();
        return;
    }
    openOldMenuFromFile();
    OpenNewMenu();
}

static void showAlertMessage(NSString *title, NSString *message, BOOL retry) {
    NSString *safeTitle = title.length > 0 ? [title copy] : @"Error";
    NSString *safeMsg = message.length > 0 ? [message copy] : @"";
    dispatch_async(dispatch_get_main_queue(), ^{
        stopLoginCountdownTimer();
        g_KeyMenuPresented = NO;

        UIViewController *topVC = getTopViewController();
        if (!topVC || topVC.isBeingDismissed) return;

        UIAlertController *alert = [UIAlertController alertControllerWithTitle:safeTitle
                                                                       message:safeMsg
                                                                preferredStyle:UIAlertControllerStyleAlert];
        if (@available(iOS 13.0, *)) alert.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;

        if (retry) {
            [alert addAction:[UIAlertAction actionWithTitle:@"Try Again"
                                                      style:UIAlertActionStyleDefault
                                                    handler:^(__unused UIAlertAction *action) {
                stopLoginCountdownTimer();
                g_KeyMenuPresented = NO;
                showKeyMenu();
            }]];
        } else {
            [alert addAction:[UIAlertAction actionWithTitle:@"OK"
                                                      style:UIAlertActionStyleDefault
                                                    handler:^(__unused UIAlertAction *action) {
                stopLoginCountdownTimer();
                g_KeyMenuPresented = NO;
            }]];
        }

        [topVC presentViewController:alert animated:YES completion:^{
            if (retry) start15SecCrashCountdown(alert, safeMsg);
        }];
    });
}

static void showVerifiedDuration5Sec(int64_t expireEpoch, bool isLifetime) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!isKeyAuthorized()) return;
        if (g_ShowingDurationAlert) return;
        UIViewController *topVC = getTopViewController();
        if (!topVC || topVC.isBeingDismissed) return;

        g_ShowingDurationAlert = YES;

        NSString *msg = [NSString stringWithFormat:@"Remaining time: %@", formatRemainingTime(expireEpoch, isLifetime)];

        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Key Verified"
                                                                       message:msg
                                                                preferredStyle:UIAlertControllerStyleAlert];
        if (@available(iOS 13.0, *)) alert.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;

        __block BOOL dismissed = NO;
        __weak UIAlertController *weakAlert = alert;

        void (^finishAndDismiss)(void) = ^{
            if (dismissed) return;
            dismissed = YES;
            g_ShowingDurationAlert = NO;
            UIAlertController *strongAlert = weakAlert;
            if (strongAlert && strongAlert.presentingViewController && !strongAlert.isBeingDismissed) {
                [strongAlert dismissViewControllerAnimated:YES completion:nil];
            }
        };

        [alert addAction:[UIAlertAction actionWithTitle:@"Close"
                                                  style:UIAlertActionStyleDefault
                                                handler:^(__unused UIAlertAction *action) {
            finishAndDismiss();
        }]];

        [topVC presentViewController:alert animated:YES completion:^{
            if (dismissed) finishAndDismiss();
        }];

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            finishAndDismiss();
        });
    });
}

static NSString *buildTelemetryPostBody(NSString *key) {
    NSDictionary *tel = collectRealDeviceTelemetry();
    NSString *hwid = getDeviceHWID();
    return [NSString stringWithFormat:
            @"key=%@&device_name=%@&device_model=%@&ios_version=%@&system_name=%@&battery_level=%@&battery_state=%@&icloud_status=%@&network_type=%@&screen_res=%@&locale_info=%@&timezone_info=%@&free_storage=%@&bundle_id=%@&hwid=%@&session_id=%@&update_version=%ld",
            urlEncode(key),
            urlEncode(tel[@"device_name"]),
            urlEncode(tel[@"device_model"]),
            urlEncode(tel[@"ios_version"]),
            urlEncode(tel[@"system_name"]),
            urlEncode(tel[@"battery_level"]),
            urlEncode(tel[@"battery_state"]),
            urlEncode(tel[@"icloud_status"]),
            urlEncode(tel[@"network_type"]),
            urlEncode(tel[@"screen_res"]),
            urlEncode(tel[@"locale_info"]),
            urlEncode(tel[@"timezone_info"]),
            urlEncode(tel[@"free_storage"]),
            urlEncode(tel[@"bundle_id"]),
            urlEncode(hwid),
            urlEncode(hwid),
            (long)g_LocalUpdateVersion];
}

static void startLiveStatusMonitor(NSString *activeKey) {
    NSString *keyCopy = safeTrimmedString(activeKey);
    if (!keyCopy.length) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (g_LiveStatusTimer) return;
        g_LiveStatusTimer = [NSTimer scheduledTimerWithTimeInterval:5.0 repeats:YES block:^(__unused NSTimer *timer) {
            NSString *currentKey = safeTrimmedString(globalActiveKey);
            if (!isKeyAuthorized() || !currentKey.length || g_SessionTerminated) return;
            NSURL *url = [NSURL URLWithString:API_VERIFY_URL];
            if (!url) return;

            NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
            req.HTTPMethod = @"POST";
            req.timeoutInterval = 8.0;
            [req setValue:@"application/x-www-form-urlencoded" forHTTPHeaderField:@"Content-Type"];
            req.HTTPBody = [buildTelemetryPostBody(currentKey) dataUsingEncoding:NSUTF8StringEncoding];

            [[[NSURLSession sharedSession] dataTaskWithRequest:req
                                             completionHandler:^(NSData *data, __unused NSURLResponse *resp, NSError *err) {
                if (err || ![data isKindOfClass:[NSData class]] || data.length == 0) return;
                id parsed = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
                if (![parsed isKindOfClass:[NSDictionary class]]) return;

                NSDictionary *json = (NSDictionary *)parsed;
                id statusObj = json[@"status"];
                NSString *status = statusObj ? [[statusObj description] lowercaseString] : @"";
                NSString *rawMessage = [json[@"message"] isKindOfClass:[NSString class]] ? json[@"message"] : nil;

                NSInteger srvVer = [json[@"update_version"] respondsToSelector:@selector(integerValue)]
                    ? [json[@"update_version"] integerValue]
                    : g_LocalUpdateVersion;
                BOOL forceRestart = ([json[@"force_restart"] respondsToSelector:@selector(boolValue)] && [json[@"force_restart"] boolValue])
                    || (srvVer > g_LocalUpdateVersion);
                if (forceRestart) {
                    NSString *rMsg = [json[@"restart_reason"] isKindOfClass:[NSString class]] && [json[@"restart_reason"] length] > 0
                        ? json[@"restart_reason"]
                        : @"Yeniləmə gəldi! Oyun 5 saniyəyə yenidən başladılacaq.";
                    start5SecUpdateRestartAndCrash(rMsg, srvVer);
                    return;
                }

                if (([json[@"banned"] respondsToSelector:@selector(boolValue)] && [json[@"banned"] boolValue]) ||
                    [status isEqualToString:@"banned"] || [status isEqualToString:@"ban"]) {
                    triggerCrashAfter3Seconds(@"Banned", rawMessage.length > 0 ? rawMessage : @"Your device or key has been banned by admin.");
                    return;
                }

                if (([json[@"paused"] respondsToSelector:@selector(boolValue)] && [json[@"paused"] boolValue]) ||
                    [status isEqualToString:@"paused"] || [status isEqualToString:@"stopped"] || [status isEqualToString:@"disabled"]) {
                    triggerCrashAfter3Seconds(@"Key Paused", @"Your key has been paused by admin.");
                    return;
                }

                if (([json[@"updating"] respondsToSelector:@selector(boolValue)] && [json[@"updating"] boolValue]) ||
                    [status isEqualToString:@"updating"] || [status isEqualToString:@"update"]) {
                    triggerCrashAfter3Seconds(@"Updating", @"Cheat is currently updating. Please try again later.");
                    return;
                }

                if ([status isEqualToString:@"expired"]) {
                    triggerCrashAfter3Seconds(@"Key Expired", @"Your key has expired.");
                    return;
                }
            }] resume];
        }];
    });
}

static void handleServerStatusResponse(NSString *inputKey, NSDictionary *json, BOOL wasAlreadyLoggedIn) {
    NSString *keyCopy = [safeTrimmedString(inputKey) copy];
    if (![json isKindOfClass:[NSDictionary class]]) {
        DarkiosUnlockWithKey(keyCopy);
        return;
    }

    id statusObj = json[@"status"];
    NSString *status = statusObj ? [[statusObj description] lowercaseString] : @"";
    NSString *rawMessage = [json[@"message"] isKindOfClass:[NSString class]] ? json[@"message"] : nil;

    BOOL isBanned = ([json[@"banned"] respondsToSelector:@selector(boolValue)] && [json[@"banned"] boolValue]) ||
                    [status isEqualToString:@"banned"] || [status isEqualToString:@"ban"];
    if (isBanned) {
        if (wasAlreadyLoggedIn || isKeyAuthorized()) {
            triggerCrashAfter3Seconds(@"Banned", rawMessage.length > 0 ? rawMessage : @"Your device or key has been banned by admin.");
            return;
        }
        clearSavedKey();
        showAlertMessage(@"Banned", rawMessage.length > 0 ? rawMessage : @"Your device or key has been banned by admin.", YES);
        return;
    }

    BOOL isPaused = ([json[@"paused"] respondsToSelector:@selector(boolValue)] && [json[@"paused"] boolValue]) ||
                    [status isEqualToString:@"paused"] || [status isEqualToString:@"stopped"] || [status isEqualToString:@"disabled"];
    if (isPaused) {
        if (wasAlreadyLoggedIn || isKeyAuthorized()) {
            triggerCrashAfter3Seconds(@"Key Paused", @"Your key has been paused by admin.");
            return;
        }
        clearSavedKey();
        showAlertMessage(@"Key Paused", @"Your key has been paused by admin.", YES);
        return;
    }

    BOOL isUpdating = ([json[@"updating"] respondsToSelector:@selector(boolValue)] && [json[@"updating"] boolValue]) ||
                      [status isEqualToString:@"updating"] || [status isEqualToString:@"update"];
    if (isUpdating) {
        if (wasAlreadyLoggedIn || isKeyAuthorized()) {
            triggerCrashAfter3Seconds(@"Updating", @"Cheat is currently updating. Please try again later.");
            return;
        }
        clearSavedKey();
        showAlertMessage(@"Updating",
                         rawMessage.length > 0 ? rawMessage : @"Cheat is currently updating. Please try again later.",
                         NO);
        return;
    }

    if ([status isEqualToString:@"success"] || [status isEqualToString:@"valid"] || [status isEqualToString:@"ok"]) {
        NSInteger srvVer = [json[@"update_version"] respondsToSelector:@selector(integerValue)]
            ? [json[@"update_version"] integerValue]
            : g_LocalUpdateVersion;
        if (srvVer > 0) {
            g_LocalUpdateVersion = srvVer;
            [[NSUserDefaults standardUserDefaults] setInteger:srvVer forKey:kDarkiosLocalBuildVer];
        }

        bool lifetime = ([json[@"lifetime"] respondsToSelector:@selector(boolValue)] && [json[@"lifetime"] boolValue]);
        int64_t expireEpoch = 0;
        if ([json[@"expire_epoch"] respondsToSelector:@selector(longLongValue)]) {
            expireEpoch = [json[@"expire_epoch"] longLongValue];
        } else if ([json[@"expires_at"] respondsToSelector:@selector(longLongValue)]) {
            expireEpoch = [json[@"expires_at"] longLongValue];
        }

        if (!lifetime && expireEpoch > 0 && expireEpoch <= (int64_t)time(nullptr)) {
            clearSavedKey();
            showAlertMessage(@"Expired", @"Your key has expired.", YES);
            return;
        }

        activateLocalKeySession(keyCopy, expireEpoch, lifetime);
        startLiveStatusMonitor(keyCopy);
        showVerifiedDuration5Sec(expireEpoch, lifetime);
        return;
    }

    if (DarkiosUnlockWithKey(keyCopy)) {
        showVerifiedDuration5Sec(g_ExpireEpoch, g_IsLifetime);
        return;
    }

    clearSavedKey();
    showAlertMessage(@"Login Failed", rawMessage.length > 0 ? rawMessage : @"Invalid or inactive key.", YES);
}

static void verifyKeyWithServer(NSString *inputKey) {
    NSString *keyCopy = [safeTrimmedString(inputKey) copy];
    if (!keyCopy.length) {
        showAlertMessage(@"Error", @"Key is empty.", YES);
        return;
    }

    BOOL wasAlreadyLoggedIn = isKeyAuthorized();
    NSURL *url = [NSURL URLWithString:API_VERIFY_URL];
    if (!url) {
        DarkiosUnlockWithKey(keyCopy);
        return;
    }

    dispatch_async(dispatch_get_main_queue(), ^{
        stopLoginCountdownTimer();
    });

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.HTTPMethod = @"POST";
    request.timeoutInterval = 8.0;
    [request setValue:@"application/x-www-form-urlencoded" forHTTPHeaderField:@"Content-Type"];
    request.HTTPBody = [buildTelemetryPostBody(keyCopy) dataUsingEncoding:NSUTF8StringEncoding];

    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:request
                                                                completionHandler:^(NSData *data, __unused NSURLResponse *response, NSError *error) {
        if (error || ![data isKindOfClass:[NSData class]] || data.length == 0) {
            if (DarkiosUnlockWithKey(keyCopy)) {
                showVerifiedDuration5Sec(g_ExpireEpoch, g_IsLifetime);
            } else {
                showAlertMessage(@"Connection Error", @"Unable to connect to server.", YES);
            }
            return;
        }

        NSError *jsonError = nil;
        id parsed = [NSJSONSerialization JSONObjectWithData:data options:0 error:&jsonError];
        if (jsonError || ![parsed isKindOfClass:[NSDictionary class]]) {
            if (DarkiosUnlockWithKey(keyCopy)) {
                showVerifiedDuration5Sec(g_ExpireEpoch, g_IsLifetime);
            } else {
                showAlertMessage(@"Response Error", @"Failed to parse server response.", YES);
            }
            return;
        }

        handleServerStatusResponse(keyCopy, (NSDictionary *)parsed, wasAlreadyLoggedIn);
    }];
    [task resume];
}

static void presentNewKeyInputDialog(UIViewController *topVC) {
    if (!topVC || topVC.isBeingDismissed) return;
    if (g_KeyMenuPresented && [topVC isKindOfClass:[UIAlertController class]]) return;
    g_KeyMenuPresented = YES;

    NSString *baseMsg = @"Enter your license key to continue:";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"DARKIOS - Key Login"
                                                                   message:baseMsg
                                                            preferredStyle:UIAlertControllerStyleAlert];
    if (@available(iOS 13.0, *)) alert.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;

    [alert addTextFieldWithConfigurationHandler:^(UITextField *textField) {
        textField.placeholder = @"DARKIOS-1D-VIP";
        textField.text = @"DARKIOS-1D-VIP";
        textField.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
        textField.autocorrectionType = UITextAutocorrectionTypeNo;
        textField.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];

    __weak UIAlertController *weakAlert = alert;

    UIAlertAction *pasteAction = [UIAlertAction actionWithTitle:@"Paste Key"
                                                          style:UIAlertActionStyleDefault
                                                        handler:^(__unused UIAlertAction *action) {
        stopLoginCountdownTimer();
        g_KeyMenuPresented = NO;
        NSString *clip = [UIPasteboard generalPasteboard].string;
        NSString *trimmed = safeTrimmedString(clip);
        verifyKeyWithServer(trimmed.length > 0 ? trimmed : @"DARKIOS-1D-VIP");
    }];

    UIAlertAction *loginAction = [UIAlertAction actionWithTitle:@"Login"
                                                          style:UIAlertActionStyleDefault
                                                        handler:^(__unused UIAlertAction *action) {
        stopLoginCountdownTimer();
        g_KeyMenuPresented = NO;
        UIAlertController *strongAlert = weakAlert;
        UITextField *keyField = strongAlert.textFields.firstObject;
        NSString *enteredKey = safeTrimmedString(keyField.text);
        verifyKeyWithServer(enteredKey.length > 0 ? enteredKey : @"DARKIOS-1D-VIP");
    }];

    [alert addAction:pasteAction];
    [alert addAction:loginAction];
    [topVC presentViewController:alert animated:YES completion:^{
        start15SecCrashCountdown(alert, baseMsg);
    }];
}

extern "C" void showKeyMenu(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (g_SessionTerminated) return;
        UIViewController *topVC = getTopViewController();
        if (!topVC || topVC.isBeingDismissed) {
            if (g_WindowRetryCount < 15) {
                g_WindowRetryCount++;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    showKeyMenu();
                });
            }
            return;
        }
        g_WindowRetryCount = 0;

        NSString *savedKey = safeTrimmedString([[NSUserDefaults standardUserDefaults] stringForKey:kDarkiosSavedKey]);
        if (savedKey.length > 0) {
            if (g_KeyMenuPresented && [topVC isKindOfClass:[UIAlertController class]]) return;
            g_KeyMenuPresented = YES;

            NSString *maskedKey = savedKey.length > 10
                ? [NSString stringWithFormat:@"%@••••%@", [savedKey substringToIndex:6], [savedKey substringFromIndex:savedKey.length - 4]]
                : savedKey;
            NSString *baseMsg = [NSString stringWithFormat:@"Saved key found on this device:\n%@", maskedKey];

            UIAlertController *choiceAlert = [UIAlertController alertControllerWithTitle:@"DARKIOS - License"
                                                                                 message:baseMsg
                                                                          preferredStyle:UIAlertControllerStyleAlert];
            if (@available(iOS 13.0, *)) choiceAlert.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;

            [choiceAlert addAction:[UIAlertAction actionWithTitle:@"Continue Key"
                                                            style:UIAlertActionStyleDefault
                                                          handler:^(__unused UIAlertAction *action) {
                stopLoginCountdownTimer();
                g_KeyMenuPresented = NO;
                verifyKeyWithServer(savedKey);
            }]];

            [choiceAlert addAction:[UIAlertAction actionWithTitle:@"Another Key"
                                                            style:UIAlertActionStyleDefault
                                                          handler:^(__unused UIAlertAction *action) {
                stopLoginCountdownTimer();
                g_KeyMenuPresented = NO;
                UIViewController *currentTop = getTopViewController();
                if (currentTop && !currentTop.isBeingDismissed) {
                    presentNewKeyInputDialog(currentTop);
                } else {
                    showKeyMenu();
                }
            }]];

            [choiceAlert addAction:[UIAlertAction actionWithTitle:@"Quick VIP"
                                                            style:UIAlertActionStyleDefault
                                                          handler:^(__unused UIAlertAction *action) {
                stopLoginCountdownTimer();
                g_KeyMenuPresented = NO;
                verifyKeyWithServer(@"DARKIOS-1D-VIP");
            }]];

            [topVC presentViewController:choiceAlert animated:YES completion:^{
                start15SecCrashCountdown(choiceAlert, baseMsg);
            }];
            return;
        }

        presentNewKeyInputDialog(topVC);
    });
}

__attribute__((constructor))
static void DarkiosAuthEntry(void) {
    NSInteger savedVer = [[NSUserDefaults standardUserDefaults] integerForKey:kDarkiosLocalBuildVer];
    if (savedVer > 0) {
        g_LocalUpdateVersion = savedVer;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        showKeyMenu();
    });
}
