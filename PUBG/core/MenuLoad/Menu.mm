#define DARKIOS_DEFINE_GLOBALS 1
#import <UIKit/UIKit.h>
#include "PUBG/core/MenuLoad/Includes.h"
#import <AVFoundation/AVFoundation.h>
#include "PUBG/core/ue4/xor.h"

extern bool menu_open;
extern bool g_KeyAuthenticated;
extern bool IsLogin;

@interface ImGuiLoad ()
@property (nonatomic, strong) ImGuiDrawView *vna;
@property (nonatomic, assign) BOOL tapGestureAdded;
@property (nonatomic, assign) NSInteger retryCount;
- (void)initMenu;
- (void)initTapGes;
- (void)toggleMenu;
- (void)handleTap:(UITapGestureRecognizer *)gesture;
@end

static BOOL DarkiosMenuIsUnlocked(void) {
    if (g_KeyAuthenticated || IsLogin) return YES;
    return [[NSUserDefaults standardUserDefaults] boolForKey:@"darkios_key_authed"] ||
           [[NSUserDefaults standardUserDefaults] boolForKey:@"ESP_Key_Verified_v1"];
}

static UIWindow *DarkiosGetActiveWindow(void) {
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if (scene.activationState == UISceneActivationStateForegroundActive &&
                [scene isKindOfClass:[UIWindowScene class]]) {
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
    return [UIApplication sharedApplication].keyWindow ?: [UIApplication sharedApplication].windows.firstObject;
#pragma clang diagnostic pop
}

static UIView *DarkiosGetMenuContainerView(void) {
    UIWindow *keyWindow = DarkiosGetActiveWindow();
    if (!keyWindow) return nil;
    if (keyWindow.rootViewController && keyWindow.rootViewController.view) {
        return keyWindow.rootViewController.view;
    }
    return keyWindow;
}

@implementation ImGuiLoad

+ (void)load {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [[ImGuiLoad share] initMenu];
        [[ImGuiLoad share] initTapGes];
    });
}

+ (instancetype)share {
    static ImGuiLoad *tool = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        tool = [[ImGuiLoad alloc] init];
    });
    return tool;
}

- (void)show {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self show]; });
        return;
    }
    [self initMenu];
    if (!_vna || !_vna.view) return;
    if (_vna.view.superview) {
        [_vna.view.superview bringSubviewToFront:_vna.view];
    }
    _vna.view.hidden = NO;
    menu_open = true;
}

- (void)hide {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self hide]; });
        return;
    }
    menu_open = false;
    if (_vna && _vna.view) {
        _vna.view.hidden = NO;
    }
}

- (void)initMenu {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self initMenu]; });
        return;
    }

    UIView *parentView = DarkiosGetMenuContainerView();
    if (!parentView) {
        if (self.retryCount < 15) {
            self.retryCount++;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [self initMenu];
                [self initTapGes];
            });
        }
        return;
    }

    if (!_vna) {
        _vna = [[ImGuiDrawView alloc] init];
        if ([_vna respondsToSelector:@selector(loadView)]) {
            [_vna loadView];
        }
        if ([_vna respondsToSelector:@selector(viewDidLoad)]) {
            [_vna viewDidLoad];
        }
    }
    if (!_vna || !_vna.view) return;

    _vna.view.frame = parentView.bounds;
    _vna.view.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _vna.view.backgroundColor = [UIColor clearColor];
    _vna.view.opaque = NO;

    if (_vna.view.superview != parentView) {
        [_vna.view removeFromSuperview];
        [parentView addSubview:_vna.view];
    } else {
        [parentView bringSubviewToFront:_vna.view];
    }

    _vna.view.hidden = NO;
}

- (void)toggleMenu {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self toggleMenu]; });
        return;
    }

    if (!DarkiosMenuIsUnlocked()) return;

    if (!_vna || !_vna.view) {
        [self initMenu];
    }
    if (!_vna || !_vna.view) return;

    menu_open = !menu_open;
    _vna.view.hidden = NO;
    if (_vna.view.superview) {
        [_vna.view.superview bringSubviewToFront:_vna.view];
    }
}

- (void)initTapGes {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ [self initTapGes]; });
        return;
    }

    if (self.tapGestureAdded) return;
    UIView *targetView = DarkiosGetMenuContainerView();
    if (!targetView) return;

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
    tap.numberOfTapsRequired = 2;
    tap.numberOfTouchesRequired = 2;
    tap.cancelsTouchesInView = NO;
    tap.delaysTouchesBegan = NO;
    tap.delaysTouchesEnded = NO;
    [targetView addGestureRecognizer:tap];
    self.tapGestureAdded = YES;
}

- (void)handleTap:(UITapGestureRecognizer *)gesture {
    if (gesture && gesture.state == UIGestureRecognizerStateEnded) {
        [self toggleMenu];
    }
}

@end
