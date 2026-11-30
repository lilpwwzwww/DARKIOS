#define IMGUI_DEFINE_MATH_OPERATORS
#define LocalPlayer g_LocalPlayer
#import <objc/runtime.h>
#import <objc/message.h>
#import "PUBG/core/MenuLoad/DrawView.h"
#import <UIKit/UIKit.h>
#import <MetalKit/MetalKit.h>
#import <Foundation/Foundation.h>
#import <mach/mach.h>
#import <mach/vm_map.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <sys/utsname.h>
#include "PUBG/core/imgui/imgui.h"
#include "PUBG/core/imgui/imgui_impl_metal.h"
#include "PUBG/core/ue4/xor.h"
#include <cmath>
#include <algorithm>
#include <cctype>
#include <vector>
#include <string>
#include <map>
#include <unordered_map>
#include <unordered_set>
#include <cstdio>
#include <cstring>
#include "PUBG/core/Vector/Tools.h"
#include "PUBG/core/Vector/Vector3.h"
#include "PUBG/core/Vector/Vector2.h"
#include "PUBG/core/Vector/monoString.h"
#include "SDK.hpp"

#define aim g_DarkIOS_Aim
#define vis g_DarkIOS_Vis
#define itemEsp g_DarkIOS_ItemEsp
#define lootEsp g_DarkIOS_LootEsp
#include "Settings.h"

#include "gui/mywings/gui.hpp"
#include "gui/trash/hashes.hpp"
#include "gui/blur/blur.hpp"
#include "gui/trash/bytes.hpp"

#if __has_include("KeyGate.h")
#import "KeyGate.h"
#define HAS_KEYGATE 1
#else
#define HAS_KEYGATE 0
#endif

extern bool g_KeyAuthenticated;
extern bool IsLogin;
extern char g_KeyExpiryDate[64];
extern "C" BOOL DarkiosUnlockWithKey(NSString *rawKey);

#define STR(str) ENCRYPT(str)
using namespace ImGui;
using namespace SDK;
#define ALPHA (ImGuiColorEditFlags_NoTooltip|ImGuiColorEditFlags_NoInputs|ImGuiColorEditFlags_NoLabel|ImGuiColorEditFlags_AlphaBar|ImGuiColorEditFlags_InputRGB|ImGuiColorEditFlags_Float|ImGuiColorEditFlags_NoDragDrop|ImGuiColorEditFlags_PickerHueBar|ImGuiColorEditFlags_NoBorder)
#define NO_ALPHA (ImGuiColorEditFlags_NoTooltip|ImGuiColorEditFlags_NoInputs|ImGuiColorEditFlags_NoLabel|ImGuiColorEditFlags_NoAlpha|ImGuiColorEditFlags_InputRGB|ImGuiColorEditFlags_Float|ImGuiColorEditFlags_NoDragDrop|ImGuiColorEditFlags_PickerHueBar|ImGuiColorEditFlags_NoBorder)

ASTExtraPlayerCharacter* g_LocalPlayer = nullptr;
ASTExtraPlayerController* g_PlayerController = nullptr;
UFont* tslFont = nullptr;
int enemyCount = 0;
bool menu_open = false;

static char g_KeyInputBuf[128] = "DARKIOS-1D-VIP";
static bool g_AntiBanEnabled = true;
static bool g_WatermarkEnabled = true;
static bool g_HandModeEnabled = false;
static bool g_HideRecordEnabled = false;
static char g_KeyTillText[64] = "Active";
static id<MTLTexture> g_DarkIOSLogoTex = nil;
static CGSize g_DarkIOSLogoSize = CGSizeZero;
static ImGuiDrawView* g_OverlayController = nil;
static UIWindow* g_OverlayWindow = nil;
static UITextField* g_SecureCaptureField = nil;
static UIView* g_SecureCaptureView = nil;
static BOOL g_OverlayAttached = NO;
static CGRect g_WatermarkHitRect = CGRectZero;
static CGRect g_MenuWindowRect = CGRectZero;
static CGRect g_SettingsWindowRect = CGRectZero;

static bool g_SearchOpen = false;
static char g_SearchBuf[128] = "";
static bool g_SettingsWinOpen = false;
static float g_MenuWidth = 690.0f;
static float g_MenuHeight = 500.0f;

static bool mod_ar_sniper = false;
static bool mod_full_gun = false;
static bool mod_gun_god = false;
static bool mod_gun_up = false;
static bool mod_gun_up_v2 = false;
static bool mod_no_recoil = false;
static bool mod_fast_weapon = false;
static bool mod_weapon_size = false;
static bool mod_gun_god_x = false;
static bool mod_gun_god_y = false;
static bool mod_gun_god_z = false;
static float mod_weapon_size_val = 1.0f;

static bool mod_no_spread = false;
static bool mod_fast_shoot = false;
static bool mod_fast_switch = false;
static bool mod_fast_scope = false;
static bool mod_no_shake = false;
static bool mod_show_damage = false;
static bool mod_one_shoot = false;
static bool mod_bullets = false;

static bool mod_crosshair = false;
static bool mod_big_cross = false;
static bool mod_rainbow_cross = false;
static bool mod_spin_cross = false;

static bool mod_xhit = false;
static bool mod_xhit_v2 = false;
static bool mod_xhit_v3 = false;
static bool mod_xhit_v4 = false;
static bool mod_rainbow_hit = false;
static bool mod_rainbow_hit_v2 = false;
static float mod_hit_size = 1.0f;

static bool mod_boost_jump = false;
static float mod_jump_height = 600.0f;
static bool mod_bunny_jump = false;
static bool mod_fly_player = false;
static bool mod_auto_jump = false;
static bool mod_speed_knock = false;
static bool mod_boost_jump_v2 = false;
static float mod_jump_val = 1.0f;
static bool mod_bunny_jump_v2 = false;
static bool mod_bunny_jump_v3 = false;

static bool mod_god_view = false;
static bool mod_no_gravity = false;
static bool mod_long_peek = false;
static bool mod_crazy_player = false;
static bool mod_remove_fog = false;
static bool mod_dead_state = false;
static bool mod_player_size = false;
static float mod_player_size_val = 1.0f;
static bool mod_wide_view = false;
static float mod_tpp_val = 90.0f;

static bool mod_fast_swim = false;
static bool mod_fast_swim_v2 = false;

static bool mod_car_fly = false;
static float mod_car_x = 0.0f;
static float mod_car_y = 0.0f;
static float mod_car_z = 250.0f;
static bool mod_car_fast = false;
static float mod_car_speed_val = 2.0f;

static bool mod_flash_parachute = false;
static bool mod_flash_parachute_v2 = false;
static bool mod_flash_parachute_v3 = false;
static bool mod_up_parachute = false;
static bool mod_auto_parachute = false;

static bool mod_peek_fly = false;
static bool mod_tiger_jump = false;
static float mod_gravity_val = 1.0f;
static bool mod_multi_jump = false;
static float mod_vip_jump_val = 1.0f;
static bool mod_jump_session_8 = false;
static float mod_velocity_val = 1.0f;
static float mod_air_val = 1.0f;
static float mod_fly_val = 1.0f;
static float mod_energy_scale = 1.0f;
static float mod_gravity_scale = 1.0f;
static float mod_game_speed = 1.0f;

static bool mod_god_view_fixed = false;
static bool mod_magic_bullet = false;
static float mod_magic_x = 200.0f;
static float mod_magic_y = 300.0f;
static float mod_magic_z = 400.0f;
static bool mod_change_crespo_shoot = false;

static bool mod_slow_motion_ban = false;
static float mod_slow_gravity = 1.0f;
static bool mod_slow_motion_v2 = false;
static float mod_slow_time = 1.0f;

void (*orig_shoot_event)(USTExtraShootWeaponComponent*, FVector, FRotator, ASTExtraShootWeapon*, int) = nullptr;
void (*orig_throw_grenade)(ASTExtraWeapon*, FVector, FRotator) = nullptr;
void (*orig_shoot_underbarrel)(ASTExtraWeapon*, FVector, FRotator) = nullptr;
void (*orig_process_event)(UObject*, UFunction*, void*) = nullptr;

static std::unordered_set<uintptr_t> g_HookedVtables;
static std::unordered_map<uintptr_t, void*> g_OrigProcessEventMap;

static inline std::string ToLowerStr(const char* s) {
    if (!s) return "";
    std::string out(s);
    for (char& c : out) {
        c = (char)std::tolower((unsigned char)c);
    }
    return out;
}

static inline bool MatchSearchQuery(const char* label, const char* query) {
    if (!query || query[0] == '\0') return true;
    if (!label || label[0] == '\0') return false;
    std::string l = ToLowerStr(label);
    std::string q = ToLowerStr(query);
    if (l.find(q) != std::string::npos) return true;
    if (l.size() >= q.size() && l.compare(0, q.size(), q) == 0) return true;
    if (l.size() >= q.size() && l.compare(l.size() - q.size(), q.size(), q) == 0) return true;
    return false;
}

static void ApplyDarkIOSPalette(ImGuiStyle& style) {
    ImVec4 accentMain   = ImVec4(0.85f, 0.85f, 0.88f, 1.00f);
    ImVec4 accentHover  = ImVec4(1.00f, 1.00f, 1.00f, 1.00f);
    ImVec4 accentActive = ImVec4(0.62f, 0.62f, 0.66f, 1.00f);

    style.Colors[ImGuiCol_WindowBg]         = ImVec4(0.04f, 0.04f, 0.05f, 0.96f);
    style.Colors[ImGuiCol_ChildBg]          = ImVec4(0.07f, 0.07f, 0.09f, 0.96f);
    style.Colors[ImGuiCol_PopupBg]          = ImVec4(0.08f, 0.08f, 0.10f, 0.98f);
    style.Colors[ImGuiCol_Border]           = ImVec4(0.20f, 0.20f, 0.24f, 0.90f);
    style.Colors[ImGuiCol_Text]             = ImVec4(0.97f, 0.97f, 0.98f, 1.00f);
    style.Colors[ImGuiCol_TextDisabled]     = ImVec4(0.58f, 0.58f, 0.64f, 1.00f);
    style.Colors[ImGuiCol_FrameBg]          = ImVec4(0.12f, 0.12f, 0.15f, 1.00f);
    style.Colors[ImGuiCol_FrameBgHovered]   = ImVec4(0.18f, 0.18f, 0.22f, 1.00f);
    style.Colors[ImGuiCol_FrameBgActive]    = accentActive;
    style.Colors[ImGuiCol_CheckMark]        = accentHover;
    style.Colors[ImGuiCol_SliderGrab]       = accentMain;
    style.Colors[ImGuiCol_SliderGrabActive] = accentHover;
    style.Colors[ImGuiCol_Button]           = ImVec4(0.13f, 0.13f, 0.16f, 1.00f);
    style.Colors[ImGuiCol_ButtonHovered]    = ImVec4(0.22f, 0.22f, 0.26f, 1.00f);
    style.Colors[ImGuiCol_ButtonActive]     = accentActive;
    style.Colors[ImGuiCol_Header]           = ImVec4(0.18f, 0.18f, 0.22f, 1.00f);
    style.Colors[ImGuiCol_HeaderHovered]    = ImVec4(0.25f, 0.25f, 0.30f, 1.00f);
    style.Colors[ImGuiCol_HeaderActive]     = accentActive;
    style.Colors[ImGuiCol_Separator]        = ImVec4(0.20f, 0.20f, 0.24f, 0.85f);
}

static inline bool IsValidPtr(const void* ptr) {
    if (!ptr) return false;
    uintptr_t addr = reinterpret_cast<uintptr_t>(ptr);
    if (addr < 0x100000100ULL || addr > 0x00007FFFFFFFFFFFULL) return false;
    if ((addr & 0x7ULL) != 0) return false;

    vm_address_t regionAddr = (vm_address_t)addr;
    vm_size_t regionSize = 0;
    vm_region_basic_info_data_64_t info;
    mach_msg_type_number_t infoCount = VM_REGION_BASIC_INFO_COUNT_64;
    mach_port_t objectName = MACH_PORT_NULL;

    kern_return_t kr = vm_region_64(
        mach_task_self(),
        &regionAddr,
        &regionSize,
        VM_REGION_BASIC_INFO_COUNT_64,
        (vm_region_info_t)&info,
        &infoCount,
        &objectName
    );
    if (objectName != MACH_PORT_NULL) {
        mach_port_deallocate(mach_task_self(), objectName);
    }
    if (kr != KERN_SUCCESS || regionSize == 0) return false;
    uintptr_t rStart = (uintptr_t)regionAddr;
    uintptr_t rEnd = rStart + (uintptr_t)regionSize;
    if (addr < rStart || addr >= rEnd) return false;
    return (info.protection & VM_PROT_READ) != 0;
}

static inline bool SafeReadBytes(const void* src, void* dst, size_t size) {
    if (!src || !dst || size == 0 || size > 0x10000) return false;
    vm_size_t outSize = 0;
    kern_return_t kr = vm_read_overwrite(
        mach_task_self(),
        (vm_address_t)reinterpret_cast<uintptr_t>(src),
        (vm_size_t)size,
        (vm_address_t)reinterpret_cast<uintptr_t>(dst),
        &outSize
    );
    return (kr == KERN_SUCCESS && outSize == size);
}

template <typename T>
static inline bool SafeRead(const void* addr, T& out) {
    if (!addr || !IsValidPtr(addr)) return false;
    return SafeReadBytes(addr, &out, sizeof(T));
}

static inline bool IsValidObject(const void* obj) {
    if (!IsValidPtr(obj)) return false;
    void* vt = nullptr;
    if (!SafeRead(obj, vt)) return false;
    return IsValidPtr(vt);
}

static inline bool IsWritablePtr(const void* ptr) {
    if (!ptr) return false;
    uintptr_t addr = reinterpret_cast<uintptr_t>(ptr);
    if (addr < 0x100000100ULL || addr > 0x00007FFFFFFFFFFFULL) return false;

    vm_address_t regionAddr = (vm_address_t)addr;
    vm_size_t regionSize = 0;
    vm_region_basic_info_data_64_t info;
    mach_msg_type_number_t infoCount = VM_REGION_BASIC_INFO_COUNT_64;
    mach_port_t objectName = MACH_PORT_NULL;

    kern_return_t kr = vm_region_64(
        mach_task_self(),
        &regionAddr,
        &regionSize,
        VM_REGION_BASIC_INFO_COUNT_64,
        (vm_region_info_t)&info,
        &infoCount,
        &objectName
    );
    if (objectName != MACH_PORT_NULL) {
        mach_port_deallocate(mach_task_self(), objectName);
    }
    if (kr != KERN_SUCCESS || regionSize == 0) return false;
    return (info.protection & VM_PROT_WRITE) != 0;
}

static inline bool WriteVtableSlot(void** vt, size_t idx, void* newFn, void** oldFn) {
    if (!vt || !IsValidPtr(vt) || !newFn) return false;
    void* targetSlot = reinterpret_cast<void*>(vt + idx);
    if (!IsValidPtr(targetSlot)) return false;

    void* currentFn = nullptr;
    if (!SafeRead(targetSlot, currentFn)) return false;
    if (currentFn == newFn) return true;

    if (oldFn && !*oldFn && IsValidPtr(currentFn)) {
        *oldFn = currentFn;
    }

    uintptr_t slotAddr = reinterpret_cast<uintptr_t>(targetSlot);
    vm_address_t pageStart = slotAddr & ~((vm_address_t)vm_page_size - 1);
    vm_size_t pageLen = vm_page_size;

    kern_return_t kr = vm_protect(mach_task_self(), pageStart, pageLen, FALSE, VM_PROT_READ | VM_PROT_WRITE);
    if (kr != KERN_SUCCESS) {
        kr = vm_protect(mach_task_self(), pageStart, pageLen, FALSE, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    }
    if (kr == KERN_SUCCESS) {
        memcpy(targetSlot, &newFn, sizeof(void*));
        vm_protect(mach_task_self(), pageStart, pageLen, FALSE, VM_PROT_READ);
        return true;
    }
    return false;
}

static bool IsAntiBanBlockedName(const std::string& fn) {
    if (!g_AntiBanEnabled) return false;
    return (fn.find(ENCRYPT("SecurityManager")) != std::string::npos ||
            fn.find(ENCRYPT("AntiCheat")) != std::string::npos ||
            fn.find(ENCRYPT("ReportCheat")) != std::string::npos ||
            fn.find(ENCRYPT("ReportLog")) != std::string::npos ||
            fn.find(ENCRYPT("UploadLog")) != std::string::npos ||
            fn.find(ENCRYPT("SendReport")) != std::string::npos ||
            fn.find(ENCRYPT("TssSDK")) != std::string::npos ||
            fn.find(ENCRYPT("Bugly")) != std::string::npos ||
            fn.find(ENCRYPT("Sentry")) != std::string::npos ||
            fn.find(ENCRYPT("AceSdk")) != std::string::npos ||
            fn.find(ENCRYPT("AnoSDK")) != std::string::npos ||
            fn.find(ENCRYPT("ClientReport")) != std::string::npos ||
            fn.find(ENCRYPT("CheatDetect")) != std::string::npos);
}

static void ActivateAntiBanGuards(void) {
    if (!g_AntiBanEnabled) return;
    @try {
        Class secMgr = objc_getClass("SecurityManager");
        if (secMgr) {
            SEL reportSel = sel_registerName("reportEvent:");
            if ([secMgr instancesRespondToSelector:reportSel]) {
                Method m = class_getInstanceMethod(secMgr, reportSel);
                if (m) {
                    method_setImplementation(m, imp_implementationWithBlock(^(id self, id evt) {}));
                }
            }
        }
    } @catch (...) {}
}

static bool IsKeyExpiredOrInvalid(void) {
    NSUserDefaults* d = [NSUserDefaults standardUserDefaults];
    double expTs = [d doubleForKey:@"darkios_key_expiry_ts"];
    if (expTs > 1000000000.0) {
        double nowTs = [[NSDate date] timeIntervalSince1970];
        if (nowTs >= expTs) {
            return true;
        }
    }
    if (g_KeyExpiryDate[0] != '\0') {
        std::string expStr = ToLowerStr(g_KeyExpiryDate);
        if (expStr.find("expired") != std::string::npos ||
            expStr.find("invalid") != std::string::npos ||
            expStr.find("banned") != std::string::npos) {
            return true;
        }
    }
    return false;
}

static bool IsKeyUnlocked(void) {
    if (IsKeyExpiredOrInvalid()) {
        g_KeyAuthenticated = false;
        IsLogin = false;
        return false;
    }
#if HAS_KEYGATE
    Class kg = objc_getClass("KeyGate");
    if (kg && [kg respondsToSelector:@selector(isUnlocked)]) {
        BOOL ok = ((BOOL (*)(id, SEL))objc_msgSend)(kg, @selector(isUnlocked));
        if (ok) {
            g_KeyAuthenticated = true;
            IsLogin = true;
            return true;
        }
    }
#endif
    if (g_KeyAuthenticated || IsLogin) {
        return true;
    }
    NSUserDefaults* d = [NSUserDefaults standardUserDefaults];
    bool savedOk = [d boolForKey:@"darkios_key_authed"] || [d boolForKey:@"ESP_Key_Verified_v1"];
    if (savedOk) {
        g_KeyAuthenticated = true;
        IsLogin = true;
        return true;
    }
    return false;
}

static void SetHandModeActive(bool enabled) {
    g_HandModeEnabled = enabled;
    if (enabled) {
        vis.boxes = false;
        vis.health = false;
        vis.skeleton = false;
        vis.self_skeleton = false;
        vis.names = false;
        vis.distance = false;
        vis.snapline = false;
        vis.indicators = false;
        itemEsp.vehicles = false;
        itemEsp.metro_chests = false;
        lootEsp.enabled = false;
        g_WatermarkEnabled = false;
        aim.show_fov = false;
        aim.silent_show_fov = false;
    }
}

static void ApplyHideRecordState(void) {
    @try {
        if (g_SecureCaptureField) {
            g_SecureCaptureField.secureTextEntry = g_HideRecordEnabled ? YES : NO;
        }
        if (g_OverlayWindow) {
            if (@available(iOS 13.0, *)) {
                g_OverlayWindow.layer.allowsGroupOpacity = NO;
            }
        }
    } @catch (...) {}
}

static bool IsScreenCurrentlyCaptured(void) {
    if (!g_HideRecordEnabled) return false;
    @try {
        if (@available(iOS 11.0, *)) {
            if ([UIScreen mainScreen].isCaptured) {
                return true;
            }
        }
    } @catch (...) {}
    return false;
}

static void PerformGuestReset(void) {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        @try {
            NSArray *paths = NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSUserDomainMask, YES);
            if (paths.count == 0) return;
            NSString *libraryDirectory = [paths objectAtIndex:0];
            NSString *preferencesDirectory = [libraryDirectory stringByAppendingPathComponent:@"Preferences"];
            NSFileManager *fileManager = [NSFileManager defaultManager];
            NSError *error = nil;

            if (![fileManager fileExistsAtPath:preferencesDirectory]) {
                [fileManager createDirectoryAtPath:preferencesDirectory withIntermediateDirectories:YES attributes:nil error:&error];
                if (error) return;
            }

            NSString *bundleIdentifier = [[NSBundle mainBundle] bundleIdentifier] ?: @"com.tencent.ig";
            NSString *uuidString = [[NSUUID UUID] UUIDString];
            NSString *plistPath = [preferencesDirectory stringByAppendingPathComponent:[NSString stringWithFormat:@"%@.plist", bundleIdentifier]];
            NSString *loginResultPath = [preferencesDirectory stringByAppendingPathComponent:@"loginResult.plist"];

            [fileManager removeItemAtPath:plistPath error:nil];
            [fileManager removeItemAtPath:loginResultPath error:nil];

            NSMutableDictionary *preferencesDict = [NSMutableDictionary dictionary];
            [preferencesDict setObject:uuidString forKey:@"com.tencent.imsdk.gid.1320"];
            [preferencesDict setObject:[NSString stringWithFormat:@"{%@}", uuidString] forKey:@"Engine/Privacy/AnonymousID"];
            [preferencesDict setObject:uuidString forKey:@"kLinkSessionUUID"];
            [preferencesDict setObject:uuidString forKey:@"kUniqueSessionUUID"];
            [preferencesDict writeToFile:plistPath atomically:YES];
        } @catch (...) {}
    });
}

static std::wstring ExtractPlayerWideName(ASTExtraPlayerCharacter* e) {
    @try {
        if (!IsValidObject(e)) return L"player";
        if (e->bEnsure) return L"bot";
        const wchar_t* raw = e->PlayerName.c_str();
        if (raw && IsValidPtr(raw)) {
            std::wstring ws(raw);
            if (!ws.empty() && ws.size() < 64) return ws;
        }
    } @catch (...) {}
    return L"player";
}

static UIImage* SanitizeLogoImage(UIImage* src) {
    if (!src || !src.CGImage) return src;
    CGImageRef cg = src.CGImage;
    size_t w = CGImageGetWidth(cg);
    size_t h = CGImageGetHeight(cg);
    if (w == 0 || h == 0 || w > 2048 || h > 2048) return src;

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    std::vector<uint8_t> pixels(w * h * 4, 0);
    CGContextRef ctx = CGBitmapContextCreate(
        pixels.data(), w, h, 8, w * 4, cs,
        kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big
    );
    CGColorSpaceRelease(cs);
    if (!ctx) return src;
    CGContextDrawImage(ctx, CGRectMake(0, 0, w, h), cg);
    CGContextRelease(ctx);

    for (size_t i = 0; i < w * h; i++) {
        size_t idx = i * 4;
        uint8_t r = pixels[idx];
        uint8_t g = pixels[idx + 1];
        uint8_t b = pixels[idx + 2];
        uint8_t a = pixels[idx + 3];
        if (a == 0) continue;

        int maxC = std::max({(int)r, (int)g, (int)b});
        int minC = std::min({(int)r, (int)g, (int)b});

        if (minC > 195 && (maxC - minC) < 28) {
            pixels[idx] = 0;
            pixels[idx + 1] = 0;
            pixels[idx + 2] = 0;
            pixels[idx + 3] = 0;
            continue;
        }

        if (maxC < 26) {
            pixels[idx] = 0;
            pixels[idx + 1] = 0;
            pixels[idx + 2] = 0;
            pixels[idx + 3] = 0;
            continue;
        }

        if (maxC < 52) {
            float alphaScale = (float)(maxC - 26) / 26.0f;
            uint8_t newA = (uint8_t)((float)a * alphaScale);
            pixels[idx]     = (uint8_t)((float)r * alphaScale);
            pixels[idx + 1] = (uint8_t)((float)g * alphaScale);
            pixels[idx + 2] = (uint8_t)((float)b * alphaScale);
            pixels[idx + 3] = newA;
        }
    }

    CGColorSpaceRef outCs = CGColorSpaceCreateDeviceRGB();
    CGContextRef outCtx = CGBitmapContextCreate(
        pixels.data(), w, h, 8, w * 4, outCs,
        kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big
    );
    CGColorSpaceRelease(outCs);
    if (!outCtx) return src;
    CGImageRef cleaned = CGBitmapContextCreateImage(outCtx);
    CGContextRelease(outCtx);
    if (!cleaned) return src;
    UIImage* outImg = [UIImage imageWithCGImage:cleaned];
    CGImageRelease(cleaned);
    return outImg ?: src;
}

static void EnsureDarkIOSLogoLoaded(id<MTLDevice> device) {
    if (!device || g_DarkIOSLogoTex) return;
    @try {
        NSFileManager* fm = [NSFileManager defaultManager];
        NSMutableArray<NSString*>* candidates = [NSMutableArray array];

        NSString* mainBundlePath = [[NSBundle mainBundle] bundlePath];
        if (mainBundlePath) {
            [candidates addObject:[mainBundlePath stringByAppendingPathComponent:@"Frameworks/darkios_logo.png"]];
            [candidates addObject:[mainBundlePath stringByAppendingPathComponent:@"darkios_logo.png"]];
        }
        NSString* resPath = [[NSBundle mainBundle] pathForResource:@"darkios_logo" ofType:@"png"];
        if (resPath) [candidates addObject:resPath];
        [candidates addObject:@"/usr/local/share/silenticum/darkios_logo.png"];
        [candidates addObject:@"/var/jb/usr/local/share/silenticum/darkios_logo.png"];

        NSBundle* clsBundle = [NSBundle bundleForClass:[ImGuiDrawView class]];
        if (clsBundle) {
            NSString* clsRes = [clsBundle pathForResource:@"darkios_logo" ofType:@"png"];
            if (clsRes) [candidates addObject:clsRes];
            if (clsBundle.bundlePath) {
                [candidates addObject:[clsBundle.bundlePath stringByAppendingPathComponent:@"darkios_logo.png"]];
            }
        }

        NSString* foundPath = nil;
        for (NSString* p in candidates) {
            if (p && [fm fileExistsAtPath:p]) {
                foundPath = p;
                break;
            }
        }
        if (!foundPath) return;

        NSData* data = [NSData dataWithContentsOfFile:foundPath];
        UIImage* rawImg = data ? [UIImage imageWithData:data] : nil;
        UIImage* img = SanitizeLogoImage(rawImg);
        if (!img || !img.CGImage) return;

        MTKTextureLoader* loader = [[MTKTextureLoader alloc] initWithDevice:device];
        NSDictionary* opts = @{
            MTKTextureLoaderOptionSRGB : @NO,
            MTKTextureLoaderOptionGenerateMipmaps : @NO
        };
        NSError* err = nil;
        id<MTLTexture> tex = [loader newTextureWithCGImage:img.CGImage options:opts error:&err];
        if (tex && !err) {
            g_DarkIOSLogoTex = tex;
            g_DarkIOSLogoSize = CGSizeMake(CGImageGetWidth(img.CGImage), CGImageGetHeight(img.CGImage));
        }
    } @catch (...) {}
}

@interface DARKIOSPassThroughWindow : UIWindow
@end

@implementation DARKIOSPassThroughWindow
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    if (!IsKeyUnlocked()) {
        return NO;
    }
    if (menu_open && !CGRectIsEmpty(g_MenuWindowRect)) {
        if (CGRectContainsPoint(g_MenuWindowRect, point)) {
            return YES;
        }
    }
    if (g_SettingsWinOpen && !CGRectIsEmpty(g_SettingsWindowRect)) {
        if (CGRectContainsPoint(g_SettingsWindowRect, point)) {
            return YES;
        }
    }
    if (g_WatermarkEnabled && !g_HandModeEnabled && !CGRectIsEmpty(g_WatermarkHitRect)) {
        if (CGRectContainsPoint(g_WatermarkHitRect, point)) {
            return YES;
        }
    }
    return NO;
}
@end

@interface DARKIOSGestureHelper : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)shared;
- (void)attachToWindow:(UIWindow*)win;
- (void)handleThreeFingerTripleTap:(UITapGestureRecognizer*)gr;
- (void)handleFiveFingerFiveTap:(UITapGestureRecognizer*)gr;
@end

@implementation DARKIOSGestureHelper {
    NSHashTable<UIWindow*>* _attachedWindows;
}

+ (instancetype)shared {
    static DARKIOSGestureHelper* inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[DARKIOSGestureHelper alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _attachedWindows = [NSHashTable weakObjectsHashTable];
    }
    return self;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)otherGestureRecognizer {
    return YES;
}

- (void)attachToWindow:(UIWindow*)win {
    if (!win || [_attachedWindows containsObject:win]) return;
    [_attachedWindows addObject:win];

    UITapGestureRecognizer* tap3 = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleThreeFingerTripleTap:)];
    tap3.numberOfTouchesRequired = 3;
    tap3.numberOfTapsRequired = 3;
    tap3.cancelsTouchesInView = NO;
    tap3.delaysTouchesBegan = NO;
    tap3.delaysTouchesEnded = NO;
    tap3.delegate = self;
    [win addGestureRecognizer:tap3];

    UITapGestureRecognizer* tap5 = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleFiveFingerFiveTap:)];
    tap5.numberOfTouchesRequired = 5;
    tap5.numberOfTapsRequired = 5;
    tap5.cancelsTouchesInView = NO;
    tap5.delaysTouchesBegan = NO;
    tap5.delaysTouchesEnded = NO;
    tap5.delegate = self;
    [win addGestureRecognizer:tap5];
}

- (void)handleThreeFingerTripleTap:(UITapGestureRecognizer*)gr {
    if (gr.state == UIGestureRecognizerStateRecognized) {
        if (!IsKeyUnlocked() || g_HandModeEnabled) return;
        menu_open = !menu_open;
    }
}

- (void)handleFiveFingerFiveTap:(UITapGestureRecognizer*)gr {
    if (gr.state == UIGestureRecognizerStateRecognized) {
        if (!IsKeyUnlocked() || !g_HandModeEnabled) return;
        menu_open = !menu_open;
    }
}
@end

static UIWindow* FindActiveGameWindow(void) {
    UIWindow* chosen = nil;
    if (@available(iOS 13.0, *)) {
        for (UIScene* scene in [UIApplication sharedApplication].connectedScenes) {
            if ([scene isKindOfClass:[UIWindowScene class]]) {
                UIWindowScene* ws = (UIWindowScene*)scene;
                for (UIWindow* win in ws.windows) {
                    if (win && win != g_OverlayWindow && !win.hidden && win.alpha > 0.01f) {
                        if (win.isKeyWindow) return win;
                        if (!chosen) chosen = win;
                    }
                }
            }
        }
    }
    if (!chosen) {
        for (UIWindow* win in [UIApplication sharedApplication].windows) {
            if (win && win != g_OverlayWindow && !win.hidden && win.alpha > 0.01f) {
                if (win.isKeyWindow) return win;
                if (!chosen) chosen = win;
            }
        }
    }
    return chosen;
}

static void EnsureOverlayAttachedToScreen(void) {
    @try {
        dispatch_async(dispatch_get_main_queue(), ^{
            @try {
                if (!g_OverlayController) {
                    g_OverlayController = [[ImGuiDrawView alloc] init];
                    [g_OverlayController loadView];
                    [g_OverlayController viewDidLoad];
                }

                UIWindow* hostWin = FindActiveGameWindow();
                if (hostWin) {
                    [[DARKIOSGestureHelper shared] attachToWindow:hostWin];
                }
                CGRect bounds = hostWin ? hostWin.bounds : [UIScreen mainScreen].bounds;

                if (!g_OverlayWindow) {
                    if (@available(iOS 13.0, *)) {
                        UIWindowScene* activeScene = nil;
                        for (UIScene* scene in [UIApplication sharedApplication].connectedScenes) {
                            if ([scene isKindOfClass:[UIWindowScene class]]) {
                                activeScene = (UIWindowScene*)scene;
                                break;
                            }
                        }
                        if (activeScene) {
                            g_OverlayWindow = [[DARKIOSPassThroughWindow alloc] initWithWindowScene:activeScene];
                        }
                    }
                    if (!g_OverlayWindow) {
                        g_OverlayWindow = [[DARKIOSPassThroughWindow alloc] initWithFrame:bounds];
                    }
                    g_OverlayWindow.frame = bounds;
                    g_OverlayWindow.backgroundColor = [UIColor clearColor];
                    g_OverlayWindow.opaque = NO;
                    g_OverlayWindow.windowLevel = UIWindowLevelNormal + 20.0;
                    g_OverlayWindow.userInteractionEnabled = YES;
                    g_OverlayWindow.hidden = NO;
                } else {
                    g_OverlayWindow.frame = bounds;
                    g_OverlayWindow.hidden = NO;
                }

                [[DARKIOSGestureHelper shared] attachToWindow:g_OverlayWindow];

                if (!g_SecureCaptureField) {
                    g_SecureCaptureField = [[UITextField alloc] initWithFrame:g_OverlayWindow.bounds];
                    g_SecureCaptureField.secureTextEntry = g_HideRecordEnabled ? YES : NO;
                    g_SecureCaptureField.userInteractionEnabled = NO;
                    g_SecureCaptureField.backgroundColor = [UIColor clearColor];
                    g_SecureCaptureView = g_SecureCaptureField.subviews.firstObject;
                    if (g_SecureCaptureView) {
                        g_SecureCaptureView.frame = g_OverlayWindow.bounds;
                        g_SecureCaptureView.userInteractionEnabled = YES;
                        g_SecureCaptureView.backgroundColor = [UIColor clearColor];
                        [g_OverlayWindow addSubview:g_SecureCaptureView];
                    }
                }

                UIView* targetContainer = g_SecureCaptureView ?: g_OverlayWindow;
                targetContainer.frame = g_OverlayWindow.bounds;

                if (g_OverlayWindow.rootViewController != g_OverlayController) {
                    g_OverlayWindow.rootViewController = g_OverlayController;
                }
                if (g_OverlayController.view.superview != targetContainer) {
                    g_OverlayController.view.frame = targetContainer.bounds;
                    g_OverlayController.view.backgroundColor = [UIColor clearColor];
                    g_OverlayController.view.opaque = NO;
                    [targetContainer addSubview:g_OverlayController.view];
                } else {
                    g_OverlayController.view.frame = targetContainer.bounds;
                }

                if (g_OverlayController.mtkView) {
                    g_OverlayController.mtkView.paused = NO;
                    g_OverlayController.mtkView.enableSetNeedsDisplay = NO;
                }
                ApplyHideRecordState();
                g_OverlayAttached = YES;
            } @catch (...) {}
        });
    } @catch (...) {}
}

uint64_t getBaseAddress(const char* n) {
    if (!n) return 0;
    for (uint32_t i = 0; i < _dyld_image_count(); i++) {
        const char* name = _dyld_get_image_name(i);
        if (name && strstr(name, n)) {
            return (uint64_t)_dyld_get_image_vmaddr_slide(i);
        }
    }
    return 0;
}

uint64_t getRealOffset(uint64_t o) {
    uint64_t base = getBaseAddress(ENCRYPT("ShadowTrackerExtra"));
    if (!base) return 0;
    uint64_t off = (o > 0x100000000ULL) ? (o - 0x100000000ULL) : o;
    return base + off;
}

long GetGlobalObjectsOffset() {
    uint64_t addr = getRealOffset(0x10A7F93E0);
    if (!addr || !IsValidPtr(reinterpret_cast<const void*>(addr))) return 0;
    void* deref = nullptr;
    if (SafeRead(reinterpret_cast<const void*>(addr), deref) && IsValidPtr(deref)) {
        return (long)deref;
    }
    return (long)addr;
}

TNameEntryArray* GetGlobalNames() {
    if (IsValidPtr(FName::GNames)) return FName::GNames;
    uint64_t addr = getRealOffset(0x105014128);
    if (!addr || !IsValidPtr(reinterpret_cast<const void*>(addr))) return nullptr;
    void* candidate = nullptr;
    if (SafeRead(reinterpret_cast<const void*>(addr), candidate) && IsValidPtr(candidate)) {
        return reinterpret_cast<TNameEntryArray*>(candidate);
    }
    return reinterpret_cast<TNameEntryArray*>(addr);
}

UWorld* GEWorld = nullptr;
int GWorldNum = 0;
TUObjectArray gobjects;

UWorld* GetFullWorld() {
    @try {
        FUObjectArray* objArr = UObject::GUObjectArray;
        if (!IsValidObject(objArr)) return nullptr;
        gobjects = objArr->ObjObjects;
        int num = gobjects.Num();
        if (num <= 0 || num > 2000000) return nullptr;

        if (GWorldNum > 0 && GWorldNum < num) {
            UObject* o = gobjects.GetByIndex(GWorldNum);
            if (IsValidObject(o) && o->IsA(UEngine::StaticClass())) {
                auto e = reinterpret_cast<UEngine*>(o);
                if (!IsValidObject(tslFont) && IsValidObject(e->MediumFont)) tslFont = e->MediumFont;
                if (IsValidObject(e->GameViewport) && IsValidObject(e->GameViewport->World)) {
                    GEWorld = e->GameViewport->World;
                    return GEWorld;
                }
            }
            GWorldNum = 0;
        }

        for (int i = 0; i < num; i++) {
            @try {
                UObject* o = gobjects.GetByIndex(i);
                if (IsValidObject(o) && o->IsA(UEngine::StaticClass())) {
                    auto e = reinterpret_cast<UEngine*>(o);
                    if (IsValidObject(e->GameViewport)) {
                        if (!IsValidObject(tslFont) && IsValidObject(e->MediumFont)) tslFont = e->MediumFont;
                        if (IsValidObject(e->GameViewport->World)) {
                            GEWorld = e->GameViewport->World;
                            GWorldNum = i;
                            return GEWorld;
                        }
                    }
                }
            } @catch (...) {}
        }
    } @catch (...) {}
    return nullptr;
}

template <class T>
void GetAllActorsInGame(std::vector<T*>& a) {
    a.clear();
    @try {
        auto w = GetFullWorld();
        if (!IsValidObject(w)) return;
        auto s = reinterpret_cast<UGameplayStatics*>(UGameplayStatics::StaticClass());
        if (!IsValidObject(s)) return;
        TArray<AActor*> arr;
        s->GetAllActorsOfClass(reinterpret_cast<UObject*>(w), T::StaticClass(), &arr);
        int cnt = arr.Num();
        if (cnt <= 0 || cnt > 30000) return;
        for (int i = 0; i < cnt; i++) {
            @try {
                if (IsValidObject(arr[i])) a.push_back(reinterpret_cast<T*>(arr[i]));
            } @catch (...) {}
        }
    } @catch (...) {}
}

float FVectorSize(const FVector& v) { return sqrtf(v.X * v.X + v.Y * v.Y + v.Z * v.Z); }
void NormalizeAngles(FRotator& a) {
    while (a.Pitch > 180) a.Pitch -= 360;
    while (a.Pitch < -180) a.Pitch += 360;
    if (a.Pitch > 89) a.Pitch = 89;
    if (a.Pitch < -89) a.Pitch = -89;
    while (a.Yaw > 180) a.Yaw -= 360;
    while (a.Yaw < -180) a.Yaw += 360;
    a.Roll = 0;
}
FVector GetCameraLocation(ASTExtraPlayerController* pc) {
    @try {
        if (IsValidObject(pc) && IsValidObject(pc->PlayerCameraManager)) {
            return pc->PlayerCameraManager->CameraCache.POV.Location;
        }
    } @catch (...) {}
    return FVector();
}
FRotator GetCameraRotation(ASTExtraPlayerController* pc) {
    @try {
        if (IsValidObject(pc) && IsValidObject(pc->PlayerCameraManager)) {
            return pc->PlayerCameraManager->CameraCache.POV.Rotation;
        }
    } @catch (...) {}
    return FRotator();
}

std::wstring GetItemNameFromID(int id) {
    static std::map<int, std::wstring> m = {
        {101001, L"akm"}, {101002, L"m16a4"}, {101003, L"scar-l"}, {101004, L"m416"},
        {101005, L"groza"}, {101006, L"aug"}, {101007, L"g36c"}, {101008, L"pp-19 bizon"},
        {101009, L"mp5k"}, {101010, L"qbu"}, {101011, L"m762"}, {101012, L"mk12"},
        {101013, L"ump45"}, {101014, L"pp-19"}, {101015, L"p90"}, {101016, L"mp7a2"},
        {102001, L"micro uzi"}, {102002, L"vector"}, {102003, L"thompson"}, {102004, L"pp-19"},
        {102005, L"ump45"}, {102006, L"mp5k"}, {103001, L"kar98k"}, {103002, L"m24"},
        {103003, L"awm"}, {103004, L"win94"}, {103005, L"mosin nagant"}, {103006, L"amr"},
        {104001, L"s12k"}, {104002, L"s686"}, {104003, L"s1897"}, {104004, L"dbs"},
        {104005, L"spas-12"}, {105001, L"mini 14"}, {105002, L"slr"}, {105003, L"mk14 ebr"},
        {105004, L"vss"}, {105005, L"qbu"}, {105006, L"sks"}, {201001, L"compensator"},
        {201002, L"compensator ar"}, {201003, L"compensator sr"}, {201004, L"flash hider"},
        {201005, L"flash hider ar"}, {201006, L"suppressor"}, {201007, L"suppressor ar"},
        {201008, L"suppressor sr"}, {202001, L"angled grip"}, {202002, L"vertical grip"},
        {202003, L"half grip"}, {202004, L"thumb grip"}, {202005, L"laser sight"},
        {203001, L"red dot"}, {203002, L"holographic"}, {203003, L"2x scope"},
        {203004, L"4x scope"}, {203005, L"6x scope"}, {203006, L"8x scope"}, {203007, L"3x scope"},
        {301001, L"9mm"}, {302001, L"7.62mm"}, {303001, L"5.56mm"}, {304001, L"12 gauge"},
        {305001, L".300 magnum"}, {306001, L"40mm he"}, {306002, L"40mm smoke"},
        {401001, L"crossbow"}, {402001, L"bolt"}, {403001, L"arrow"}, {501001, L"backpack lv1"},
        {501002, L"backpack lv2"}, {501003, L"backpack lv3"}, {501004, L"backpack lv1"},
        {501005, L"backpack lv2"}, {501006, L"backpack lv3"}, {502001, L"helmet lv1"},
        {502002, L"helmet lv2"}, {502003, L"helmet lv3"}, {502004, L"helmet lv1"},
        {502005, L"helmet lv2"}, {502006, L"helmet lv3"}, {503001, L"vest lv1"},
        {503002, L"vest lv2"}, {503003, L"vest lv3"}, {503004, L"vest lv1"},
        {503005, L"vest lv2"}, {503006, L"vest lv3"}, {601001, L"bandage"},
        {601002, L"med kit"}, {601003, L"first aid"}, {601004, L"energy drink"},
        {601005, L"first aid kit"}, {601006, L"painkiller"}, {601007, L"painkiller"},
        {601008, L"adrenaline syringe"}, {601009, L"syringe"}, {601010, L"pills"},
        {602001, L"frag grenade"}, {602002, L"smoke grenade"}, {602003, L"molotov"},
        {602004, L"frag grenade"}, {602005, L"stun grenade"}, {602006, L"c4"},
        {603001, L"flare gun"}, {603002, L"marker"}, {604001, L"gas can"},
        {106001, L"metro ak"}, {106002, L"metro m4"}, {106003, L"metro scar"},
        {106004, L"metro groza"}, {106005, L"metro mp5"}, {106006, L"metro ump"},
        {206001, L"metro scope"}, {206002, L"metro suppressor"}, {206003, L"metro grip"},
        {306001, L"metro ammo"}, {306002, L"metro ammo"}, {406001, L"metro helmet"},
        {406002, L"metro vest"}, {406003, L"metro backpack"}, {107001, L"pan"},
        {107002, L"machete"}, {107003, L"crowbar"}, {107004, L"sickle"},
        {107005, L"cleaver"}, {107006, L"pipe wrench"}, {109001, L"sticky bomb"},
        {109002, L"spike trap"}, {111001, L"jammer"}, {111002, L"battering ram"}
    };
    auto it = m.find(id);
    if (it != m.end()) return it->second;
    if (id >= 101001 && id <= 199999) return L"weapon";
    if (id >= 201001 && id <= 299999) return L"attachment";
    if (id >= 301001 && id <= 399999) return L"ammo";
    if (id >= 401001 && id <= 499999) return L"throwable";
    if (id >= 501001 && id <= 599999) return L"armor";
    if (id >= 601001 && id <= 699999) return L"medical";
    if (id >= 701001 && id <= 799999) return L"key";
    if (id >= 801001 && id <= 899999) return L"upgrade";
    if (id >= 901001 && id <= 999999) return L"skin";
    return L"item #" + std::to_wstring(id);
}

void DrawLine(AHUD* h, FVector2D a, FVector2D b, float t, FLinearColor c) {
    @try {
        if (IsScreenCurrentlyCaptured()) return;
        if (IsValidObject(h) && IsValidObject(h->Canvas)) {
            h->Canvas->K2_DrawLine(a, b, t, c);
        }
    } @catch (...) {}
}

void DrawTriangleIndicatorCanvas(AHUD* h, float cx, float cy, float hgt, float wd, float angle, FLinearColor col, bool fill) {
    @try {
        if (IsScreenCurrentlyCaptured()) return;
        if (!IsValidObject(h) || !IsValidObject(h->Canvas)) return;
        float p1x = cx + hgt * cosf(angle);
        float p1y = cy + hgt * sinf(angle);
        float p2x = cx + wd * cosf(angle + 1.8f);
        float p2y = cy + wd * sinf(angle + 1.8f);
        float p3x = cx + wd * cosf(angle - 1.8f);
        float p3y = cy + wd * sinf(angle - 1.8f);
        if (fill) {
            float minX = std::min({p1x, p2x, p3x});
            float maxX = std::max({p1x, p2x, p3x});
            float minY = std::min({p1y, p2y, p3y});
            float maxY = std::max({p1y, p2y, p3y});
            for (int px = (int)minX; px <= (int)maxX; px++) {
                for (int py = (int)minY; py <= (int)maxY; py++) {
                    float d1 = (p2x - p1x) * (py - p1y) - (p2y - p1y) * (px - p1x);
                    float d2 = (p3x - p2x) * (py - p2y) - (p3y - p2y) * (px - p2x);
                    float d3 = (p1x - p3x) * (py - p3y) - (p1y - p3y) * (px - p3x);
                    if ((d1 >= 0 && d2 >= 0 && d3 >= 0) || (d1 <= 0 && d2 <= 0 && d3 <= 0)) {
                        h->Canvas->K2_DrawLine(FVector2D(px, py), FVector2D(px + 1, py), 1.f, col);
                    }
                }
            }
        } else {
            h->Canvas->K2_DrawLine(FVector2D(p1x, p1y), FVector2D(p2x, p2y), 1.5f, col);
            h->Canvas->K2_DrawLine(FVector2D(p2x, p2y), FVector2D(p3x, p3y), 1.5f, col);
            h->Canvas->K2_DrawLine(FVector2D(p3x, p3y), FVector2D(p1x, p1y), 1.5f, col);
        }
    } @catch (...) {}
}

void DrawFOVCircle(AHUD* h, int x, int y, int r, FLinearColor c) {
    @try {
        if (IsScreenCurrentlyCaptured()) return;
        if (!IsValidObject(h) || !IsValidObject(h->Canvas) || r <= 0) return;
        float s = (float)(M_PI * 2 / 32);
        for (float a = 0; a < (float)(M_PI * 2); a += s) {
            h->Canvas->K2_DrawLine(
                FVector2D(r * cosf(a) + x, r * sinf(a) + y),
                FVector2D(r * cosf(a + s) + x, r * sinf(a + s) + y),
                1.f, c
            );
        }
    } @catch (...) {}
}

void DrawText(AHUD* h, FString t, FVector2D p, FLinearColor c, bool cx) {
    @try {
        if (IsScreenCurrentlyCaptured()) return;
        if (IsValidObject(h) && IsValidObject(h->Canvas) && IsValidObject(tslFont)) {
            h->Canvas->K2_DrawText(tslFont, t, p, c, 1.f, FLinearColor(0, 0, 0, 0), FVector2D(0, 0), cx, false, false, FLinearColor(0, 0, 0, 0));
        }
    } @catch (...) {}
}

void DrawSkeleton(AHUD* h, ASTExtraPlayerCharacter* pl, ASTExtraPlayerController* pc, UGameplayStatics* s, FLinearColor c) {
    @try {
        if (IsScreenCurrentlyCaptured()) return;
        if (!IsValidObject(pl) || !IsValidObject(pl->Mesh)) return;
        const char* n[] = {"Head", "neck_01", "spine_03", "spine_02", "spine_01", "pelvis", "upperarm_r", "lowerarm_r", "hand_r", "upperarm_l", "lowerarm_l", "hand_l", "thigh_r", "calf_r", "foot_r", "thigh_l", "calf_l", "foot_l"};
        FVector2D p[18];
        bool ok[18] = {};
        for (int i = 0; i < 18; i++) {
            FVector w = pl->GetBonePos(n[i], FVector(0, 0, 0));
            if (s->ProjectWorldToScreen(pc, w, false, &p[i])) ok[i] = true;
        }
        int conn[17][2] = {{0, 1}, {1, 2}, {2, 3}, {3, 4}, {4, 5}, {1, 6}, {6, 7}, {7, 8}, {1, 9}, {9, 10}, {10, 11}, {5, 12}, {12, 13}, {13, 14}, {5, 15}, {15, 16}, {16, 17}};
        for (auto& pr : conn) {
            if (ok[pr[0]] && ok[pr[1]]) DrawLine(h, p[pr[0]], p[pr[1]], vis.line_width, c);
        }
    } @catch (...) {}
}

ASTExtraPlayerCharacter* FindBestTarget(float fov, float maxD, int bone, bool checkVis, bool closestFirst, FRotator& outRot) {
    @try {
        if (!IsValidObject(g_LocalPlayer) || !IsValidObject(g_PlayerController)) return nullptr;
        std::vector<ASTExtraPlayerCharacter*> p;
        GetAllActorsInGame(p);
        ASTExtraPlayerCharacter* best = nullptr;
        float bestVal = FLT_MAX;
        FVector camLoc = GetCameraLocation(g_PlayerController);
        FRotator camRot = GetCameraRotation(g_PlayerController);
        for (auto e : p) {
            if (!IsValidObject(e) || e->PlayerKey == g_LocalPlayer->PlayerKey || e->TeamID == g_LocalPlayer->TeamID || e->bDead || e->bHidden) continue;
            if (!aim.vehicle_aim && e->GetCurrentVehicle()) continue;
            if (!vis.draw_bots && e->bEnsure) continue;
            float dist = e->GetDistanceTo(g_LocalPlayer) / 100.f;
            if (dist > maxD) continue;
            const char* bn = bone == 0 ? "Head" : (bone == 1 ? "neck_01" : (bone == 2 ? "spine_03" : "pelvis"));
            FVector bp = e->GetBonePos(bn, FVector(0, 0, 0));
            if (checkVis && !g_PlayerController->LineOfSightTo(e, bp, true)) continue;
            FVector dir = bp - camLoc;
            FRotator tr = UKismetMathLibrary::Conv_VectorToRotator(dir);
            NormalizeAngles(tr);
            float da = sqrtf(powf(tr.Pitch - camRot.Pitch, 2) + powf(tr.Yaw - camRot.Yaw, 2));
            if (da > fov) continue;
            float val = closestFirst ? dist : da;
            if (val < bestVal) {
                bestVal = val;
                best = e;
                outRot = tr;
            }
        }
        return best;
    } @catch (...) {
        return nullptr;
    }
}

float GetBulletSpeed() {
    @try {
        float bs = 800;
        if (!IsValidObject(g_LocalPlayer)) return bs;
        auto wm = g_LocalPlayer->WeaponManagerComponent;
        if (IsValidObject(wm)) {
            auto cw = reinterpret_cast<ASTExtraShootWeapon*>(wm->CurrentWeaponReplicated);
            if (IsValidObject(cw) && IsValidObject(cw->ShootWeaponEntityComp)) {
                bs = cw->ShootWeaponEntityComp->BulletFireSpeed;
            }
        }
        return (bs > 1.f) ? bs : 800.f;
    } @catch (...) {
        return 800.f;
    }
}

void PredictTarget(FVector& tp, ASTExtraPlayerCharacter* t, FVector origin) {
    @try {
        if (!IsValidObject(t)) return;
        FVector vel = t->GetVelocity();
        ASTExtraVehicleBase* v = t->GetCurrentVehicle();
        if (IsValidObject(v)) {
            FVector vv = v->GetVelocity();
            if (FVectorSize(vv) > 0) vel = vv;
        }
        float bs = GetBulletSpeed();
        float dist = FVectorSize(tp - origin);
        float tt = dist / bs;
        tp.X += vel.X * tt;
        tp.Y += vel.Y * tt;
        tp.Z += vel.Z * tt;
    } @catch (...) {}
}

bool HasWeaponEquipped() {
    @try {
        if (!IsValidObject(g_LocalPlayer)) return false;
        auto wm = g_LocalPlayer->WeaponManagerComponent;
        if (!IsValidObject(wm)) return false;
        int slotVal = (int)wm->GetCurrentUsingPropSlot().GetValue();
        return (slotVal >= 1 && slotVal <= 3);
    } @catch (...) {
        return false;
    }
}

static bool ShouldRunAimbotNow(ASTExtraPlayerCharacter* lp) {
    if (!aim.enabled || !IsValidObject(lp)) return false;
    if (aim.trigger_mode == 0) return true;
    bool firing = lp->bIsWeaponFiring ? true : false;
    bool aiming = lp->bIsGunADS ? true : false;
    if (aim.trigger_mode == 1) return firing;
    if (aim.trigger_mode == 2) return aiming;
    if (aim.trigger_mode == 3) return (firing || aiming);
    return true;
}

static void TeleportActorToLocation(ASTExtraPlayerCharacter* lp, FVector targetLoc) {
    @try {
        if (!IsValidObject(lp)) return;
        if (IsValidObject(lp->RootComponent)) {
            lp->RootComponent->K2_SetWorldLocation(targetLoc, false, true, nullptr);
        }
    } @catch (...) {}
}

static void TriggerTeleportNearPlayer(ASTExtraPlayerCharacter* lp) {
    @try {
        if (!IsValidObject(lp)) return;
        std::vector<ASTExtraPlayerCharacter*> list;
        GetAllActorsInGame(list);
        for (auto e : list) {
            if (!IsValidObject(e) || e->PlayerKey == lp->PlayerKey || e->TeamID == lp->TeamID || e->bDead) continue;
            FVector loc = e->K2_GetActorLocation();
            loc.X += 120.0f;
            loc.Z += 40.0f;
            TeleportActorToLocation(lp, loc);
            break;
        }
    } @catch (...) {}
}

static void TriggerTeleportNearVehicle(ASTExtraPlayerCharacter* lp) {
    @try {
        if (!IsValidObject(lp)) return;
        std::vector<ASTExtraVehicleBase*> vehs;
        GetAllActorsInGame(vehs);
        for (auto v : vehs) {
            if (!IsValidObject(v) || v->bHidden) continue;
            FVector loc = v->K2_GetActorLocation();
            loc.Z += 140.0f;
            TeleportActorToLocation(lp, loc);
            break;
        }
    } @catch (...) {}
}

static void TriggerTeleportNearLootBox(ASTExtraPlayerCharacter* lp) {
    @try {
        if (!IsValidObject(lp)) return;
        std::vector<APickUpListWrapperActor*> boxes;
        GetAllActorsInGame(boxes);
        for (auto b : boxes) {
            if (!IsValidObject(b) || b->bHidden) continue;
            FVector loc = b->K2_GetActorLocation();
            loc.Z += 80.0f;
            TeleportActorToLocation(lp, loc);
            break;
        }
    } @catch (...) {}
}

static void ApplyModFeatures(AHUD* hud, int w, int h, ASTExtraPlayerCharacter* lp, ASTExtraPlayerController* pc, UGameplayStatics* s) {
    @try {
        if (!IsValidObject(lp)) return;

        if ((mod_crosshair || mod_big_cross || mod_rainbow_cross || mod_spin_cross) && !g_HandModeEnabled && !IsScreenCurrentlyCaptured()) {
            float cx = w * 0.5f;
            float cy = h * 0.5f;
            float arm = mod_big_cross ? 22.0f : 10.0f;
            static float spinAngle = 0.0f;
            if (mod_spin_cross) spinAngle += 0.08f;
            float dx = cosf(spinAngle) * arm;
            float dy = sinf(spinAngle) * arm;
            FLinearColor cCol = mod_rainbow_cross
                ? FLinearColor(0.5f + 0.5f * sinf(spinAngle * 2.0f), 0.5f + 0.5f * cosf(spinAngle * 2.0f), 1.0f, 1.0f)
                : FLinearColor(1.0f, 1.0f, 1.0f, 0.9f);
            DrawLine(hud, FVector2D(cx - dx, cy - dy), FVector2D(cx + dx, cy + dy), 1.5f, cCol);
            DrawLine(hud, FVector2D(cx - dy, cy + dx), FVector2D(cx + dy, cy - dx), 1.5f, cCol);
        }

        if (mod_no_gravity && IsValidObject(lp->CharacterMovement)) {
            if (IsWritablePtr(&lp->CharacterMovement->GravityScale)) {
                lp->CharacterMovement->GravityScale = 0.0f;
            }
        } else if (IsValidObject(lp->CharacterMovement) && IsWritablePtr(&lp->CharacterMovement->GravityScale)) {
            lp->CharacterMovement->GravityScale = mod_gravity_scale * mod_slow_gravity * mod_gravity_val;
        }

        if ((mod_boost_jump || mod_boost_jump_v2) && IsValidObject(lp->CharacterMovement)) {
            if (IsWritablePtr(&lp->CharacterMovement->JumpZVelocity)) {
                lp->CharacterMovement->JumpZVelocity = mod_jump_height * mod_jump_val * mod_vip_jump_val;
            }
        }

        if ((mod_fly_player || mod_peek_fly) && IsValidObject(lp->RootComponent)) {
            FVector pos = lp->K2_GetActorLocation();
            pos.Z += (mod_fly_val > 0.5f ? mod_fly_val * 2.0f : 3.0f);
            TeleportActorToLocation(lp, pos);
        }

        if (mod_auto_jump && lp->bIsWeaponFiring) {
            lp->Jump();
        }

        if (mod_player_size && IsValidObject(lp->RootComponent) && IsWritablePtr(&lp->RootComponent->RelativeScale3D)) {
            lp->RootComponent->RelativeScale3D = FVector(mod_player_size_val, mod_player_size_val, mod_player_size_val);
        }

        ASTExtraVehicleBase* veh = lp->GetCurrentVehicle();
        if (IsValidObject(veh) && IsValidObject(veh->RootComponent)) {
            if (mod_car_fly) {
                FVector vPos = veh->K2_GetActorLocation();
                vPos.X += mod_car_x * 0.25f;
                vPos.Y += mod_car_y * 0.25f;
                vPos.Z += mod_car_z * 0.25f;
                veh->RootComponent->K2_SetWorldLocation(vPos, false, true, nullptr);
            }
            if (mod_car_fast) {
                FVector vel = veh->GetVelocity();
                vel.X *= mod_car_speed_val;
                vel.Y *= mod_car_speed_val;
                if (IsValidObject(lp->CharacterMovement)) {
                    lp->CharacterMovement->Velocity = vel;
                }
            }
        }

        auto wm = lp->WeaponManagerComponent;
        if (IsValidObject(wm)) {
            auto cw = reinterpret_cast<ASTExtraShootWeapon*>(wm->CurrentWeaponReplicated);
            if (IsValidObject(cw) && IsValidObject(cw->ShootWeaponEntityComp)) {
                if (mod_no_recoil && IsWritablePtr(&cw->ShootWeaponEntityComp->RecoilKickADS)) {
                    cw->ShootWeaponEntityComp->RecoilKickADS = 0.0f;
                }
                if (mod_no_spread && IsWritablePtr(&cw->ShootWeaponEntityComp->GameDeviationFactor)) {
                    cw->ShootWeaponEntityComp->GameDeviationFactor = 0.0f;
                }
                if (mod_fast_shoot && IsWritablePtr(&cw->ShootWeaponEntityComp->ShootInterval)) {
                    cw->ShootWeaponEntityComp->ShootInterval *= 0.65f;
                }
            }
            if (mod_weapon_size && IsValidObject(cw) && IsValidObject(cw->RootComponent)) {
                if (IsWritablePtr(&cw->RootComponent->RelativeScale3D)) {
                    cw->RootComponent->RelativeScale3D = FVector(mod_weapon_size_val, mod_weapon_size_val, mod_weapon_size_val);
                }
            }
        }

        if (IsValidObject(pc) && IsValidObject(pc->PlayerCameraManager)) {
            if (mod_wide_view && IsWritablePtr(&pc->PlayerCameraManager->DefaultFOV)) {
                pc->PlayerCameraManager->DefaultFOV = mod_tpp_val;
            }
        }
        if (IsValidObject(s) && IsValidObject(GetFullWorld())) {
            float timeScale = mod_slow_motion_v2 ? (mod_slow_time * 0.5f) : mod_game_speed;
            if (timeScale > 0.05f && fabsf(timeScale - 1.0f) > 0.01f) {
                s->SetGlobalTimeDilation(reinterpret_cast<UObject*>(GetFullWorld()), timeScale);
            }
        }
    } @catch (...) {}
}

void HookedShootEvent(USTExtraShootWeaponComponent* c, FVector s, FRotator r, ASTExtraShootWeapon* w, int u) {
    @try {
        FRotator tr;
        ASTExtraPlayerCharacter* t = FindBestTarget(aim.silent_fov, aim.silent_distance, aim.silent_bone, aim.silent_vis_check, aim.closest_priority, tr);
        if (!IsValidObject(t) || !aim.silent) {
            if (orig_shoot_event) orig_shoot_event(c, s, r, w, u);
            return;
        }
        FVector tp = (aim.silent_bone == 0) ? t->GetBonePos("Head", FVector(0, 0, 0)) : t->GetBonePos(aim.silent_bone == 1 ? "neck_01" : (aim.silent_bone == 2 ? "spine_03" : "pelvis"), FVector(0, 0, 0));
        if (aim.prediction) PredictTarget(tp, t, s);
        FRotator nr = UKismetMathLibrary::Conv_VectorToRotator(tp - s);
        NormalizeAngles(nr);
        if (orig_shoot_event) orig_shoot_event(c, s, nr, w, u);
    } @catch (...) {
        if (orig_shoot_event) orig_shoot_event(c, s, r, w, u);
    }
}

void HookedThrowGrenade(ASTExtraWeapon* w, FVector s, FRotator r) {
    @try {
        FRotator tr;
        ASTExtraPlayerCharacter* t = FindBestTarget(aim.silent_fov, aim.silent_distance, aim.silent_bone, aim.silent_vis_check, aim.closest_priority, tr);
        if (!IsValidObject(t) || !aim.silent) {
            if (orig_throw_grenade) orig_throw_grenade(w, s, r);
            return;
        }
        FVector tp = t->K2_GetActorLocation();
        if (aim.prediction) {
            FVector vel = t->GetVelocity();
            float tt = FVectorSize(tp - s) / 15.f;
            tp.X += vel.X * tt;
            tp.Y += vel.Y * tt;
            tp.Z += vel.Z * tt;
        }
        FVector d = tp - GetCameraLocation(g_PlayerController);
        d.Z += 150;
        FRotator nr = UKismetMathLibrary::Conv_VectorToRotator(d);
        NormalizeAngles(nr);
        if (orig_throw_grenade) orig_throw_grenade(w, s, nr);
    } @catch (...) {
        if (orig_throw_grenade) orig_throw_grenade(w, s, r);
    }
}

void HookedShootUnderbarrel(ASTExtraWeapon* w, FVector s, FRotator r) {
    @try {
        FRotator tr;
        ASTExtraPlayerCharacter* t = FindBestTarget(aim.silent_fov, aim.silent_distance, aim.silent_bone, aim.silent_vis_check, aim.closest_priority, tr);
        if (!IsValidObject(t) || !aim.silent) {
            if (orig_shoot_underbarrel) orig_shoot_underbarrel(w, s, r);
            return;
        }
        FVector tp = t->K2_GetActorLocation();
        if (aim.prediction) {
            FVector vel = t->GetVelocity();
            float tt = FVectorSize(tp - s) / 75.f;
            tp.X += vel.X * tt;
            tp.Y += vel.Y * tt;
            tp.Z += vel.Z * tt;
        }
        FVector d = tp - GetCameraLocation(g_PlayerController);
        d.Z += 50;
        FRotator nr = UKismetMathLibrary::Conv_VectorToRotator(d);
        NormalizeAngles(nr);
        if (orig_shoot_underbarrel) orig_shoot_underbarrel(w, s, nr);
    } @catch (...) {
        if (orig_shoot_underbarrel) orig_shoot_underbarrel(w, s, r);
    }
}

void SaveSettings() {
    @try {
        NSUserDefaults* d = [NSUserDefaults standardUserDefaults];
        if (!d) return;
        [d setBool:g_WatermarkEnabled forKey:@"wm"];
        [d setBool:g_AntiBanEnabled forKey:@"ab"];
        [d setBool:g_HandModeEnabled forKey:@"hm"];
        [d setBool:g_HideRecordEnabled forKey:@"hr"];
        [d setFloat:g_MenuWidth forKey:@"mw"];
        [d setFloat:g_MenuHeight forKey:@"mh"];
        [d setBool:aim.enabled forKey:@"ae"];
        [d setBool:aim.silent forKey:@"as"];
        [d setBool:aim.show_fov forKey:@"af"];
        [d setBool:aim.silent_show_fov forKey:@"asf"];
        [d setBool:aim.prediction forKey:@"ap"];
        [d setBool:aim.vis_check forKey:@"av"];
        [d setBool:aim.silent_vis_check forKey:@"asv"];
        [d setBool:aim.grenade_warning forKey:@"ag"];
        [d setBool:aim.vehicle_aim forKey:@"ava"];
        [d setBool:aim.closest_priority forKey:@"acp"];
        [d setFloat:aim.fov_size forKey:@"afs"];
        [d setFloat:aim.max_distance forKey:@"am"];
        [d setFloat:aim.silent_distance forKey:@"asd"];
        [d setFloat:aim.smooth forKey:@"asm"];
        [d setFloat:aim.silent_smooth forKey:@"ass"];
        [d setFloat:aim.silent_fov forKey:@"asfo"];
        [d setInteger:aim.target_bone forKey:@"at"];
        [d setInteger:aim.trigger_mode forKey:@"atm"];
        [d setInteger:aim.silent_bone forKey:@"asb"];
        [d setBool:vis.boxes forKey:@"vb"];
        [d setBool:vis.health forKey:@"vh"];
        [d setBool:vis.skeleton forKey:@"vs"];
        [d setBool:vis.names forKey:@"vn"];
        [d setBool:vis.distance forKey:@"vd"];
        [d setBool:vis.snapline forKey:@"vsp"];
        [d setBool:vis.indicators forKey:@"vi"];
        [d setBool:vis.indicator_fill forKey:@"vif"];
        [d setFloat:vis.indicator_size forKey:@"visz"];
        [d setFloat:vis.indicator_width forKey:@"viw"];
        [d setFloat:vis.indicator_distance forKey:@"vid"];
        [d setBool:vis.self_skeleton forKey:@"vss"];
        [d setBool:vis.draw_bots forKey:@"vdb"];
        [d setFloat:vis.line_width forKey:@"vl"];
        [d setBool:itemEsp.vehicles forKey:@"iv"];
        [d setBool:itemEsp.metro_chests forKey:@"imc"];
        [d setBool:itemEsp.snow forKey:@"is"];
        [d setFloat:itemEsp.max_distance forKey:@"im"];
        [d setBool:lootEsp.enabled forKey:@"le"];
        [d setBool:lootEsp.weapons forKey:@"lw"];
        [d setBool:lootEsp.attachments forKey:@"la"];
        [d setBool:lootEsp.scopes forKey:@"ls"];
        [d setBool:lootEsp.ammo forKey:@"lam"];
        [d setBool:lootEsp.health forKey:@"lh"];
        [d setBool:lootEsp.backpacks forKey:@"lb"];
        [d setBool:lootEsp.helmets forKey:@"lhl"];
        [d setBool:lootEsp.vests forKey:@"lv"];
        [d setBool:lootEsp.metro_items forKey:@"lm"];
        [d setBool:lootEsp.rare_only forKey:@"lr"];
        [d setFloat:lootEsp.max_distance forKey:@"lmd"];
        [d synchronize];
        ActivateAntiBanGuards();
        ApplyHideRecordState();
    } @catch (...) {}
}

void LoadSettings() {
    @try {
        NSUserDefaults* d = [NSUserDefaults standardUserDefaults];
        if (!d) return;

        g_WatermarkEnabled = ([d objectForKey:@"wm"] != nil) ? [d boolForKey:@"wm"] : YES;
        g_AntiBanEnabled = ([d objectForKey:@"ab"] != nil) ? [d boolForKey:@"ab"] : YES;
        g_HandModeEnabled = ([d objectForKey:@"hm"] != nil) ? [d boolForKey:@"hm"] : NO;
        g_HideRecordEnabled = ([d objectForKey:@"hr"] != nil) ? [d boolForKey:@"hr"] : NO;
        g_MenuWidth = ([d floatForKey:@"mw"] > 300.0f) ? [d floatForKey:@"mw"] : 690.0f;
        g_MenuHeight = ([d floatForKey:@"mh"] > 250.0f) ? [d floatForKey:@"mh"] : 500.0f;

        NSString* savedKey = [d stringForKey:@"darkios_saved_key"] ?: [d stringForKey:@"SavedDarkIOSKey"];
        if (savedKey.length > 0 && savedKey.length < sizeof(g_KeyInputBuf)) {
            const char* utf8 = savedKey.UTF8String;
            if (utf8) strlcpy(g_KeyInputBuf, utf8, sizeof(g_KeyInputBuf));
        }

        if (!IsKeyExpiredOrInvalid() && ([d boolForKey:@"darkios_key_authed"] || [d boolForKey:@"ESP_Key_Verified_v1"])) {
            g_KeyAuthenticated = true;
            IsLogin = true;
        }

        if (IsWritablePtr(g_KeyExpiryDate) && g_KeyExpiryDate[0] != '\0') {
            strlcpy(g_KeyTillText, g_KeyExpiryDate, sizeof(g_KeyTillText));
        }

        aim.enabled = [d boolForKey:@"ae"];
        aim.silent = [d boolForKey:@"as"];
        aim.show_fov = [d boolForKey:@"af"];
        aim.silent_show_fov = [d boolForKey:@"asf"];
        aim.prediction = [d boolForKey:@"ap"];
        aim.vis_check = [d boolForKey:@"av"];
        aim.silent_vis_check = [d boolForKey:@"asv"];
        aim.grenade_warning = [d boolForKey:@"ag"];
        aim.vehicle_aim = [d boolForKey:@"ava"];
        aim.closest_priority = [d boolForKey:@"acp"];
        aim.fov_size = [d floatForKey:@"afs"];
        aim.max_distance = [d floatForKey:@"am"];
        aim.silent_distance = [d floatForKey:@"asd"];
        aim.smooth = [d floatForKey:@"asm"];
        aim.silent_smooth = [d floatForKey:@"ass"];
        aim.silent_fov = [d floatForKey:@"asfo"];
        aim.target_bone = (int)[d integerForKey:@"at"];
        aim.trigger_mode = (int)[d integerForKey:@"atm"];
        aim.silent_bone = (int)[d integerForKey:@"asb"];
        vis.boxes = [d boolForKey:@"vb"];
        vis.health = [d boolForKey:@"vh"];
        vis.skeleton = [d boolForKey:@"vs"];
        vis.names = [d boolForKey:@"vn"];
        vis.distance = [d boolForKey:@"vd"];
        vis.snapline = [d boolForKey:@"vsp"];
        vis.indicators = [d boolForKey:@"vi"];
        vis.indicator_fill = [d boolForKey:@"vif"];
        vis.indicator_size = [d floatForKey:@"visz"];
        vis.indicator_width = [d floatForKey:@"viw"];
        vis.indicator_distance = [d floatForKey:@"vid"];
        vis.self_skeleton = [d boolForKey:@"vss"];
        vis.draw_bots = [d boolForKey:@"vdb"];
        vis.line_width = [d floatForKey:@"vl"];
        itemEsp.vehicles = [d boolForKey:@"iv"];
        itemEsp.metro_chests = [d boolForKey:@"imc"];
        itemEsp.snow = [d boolForKey:@"is"];
        itemEsp.max_distance = [d floatForKey:@"im"];
        lootEsp.enabled = [d boolForKey:@"le"];
        lootEsp.weapons = [d boolForKey:@"lw"];
        lootEsp.attachments = [d boolForKey:@"la"];
        lootEsp.scopes = [d boolForKey:@"ls"];
        lootEsp.ammo = [d boolForKey:@"lam"];
        lootEsp.health = [d boolForKey:@"lh"];
        lootEsp.backpacks = [d boolForKey:@"lb"];
        lootEsp.helmets = [d boolForKey:@"lhl"];
        lootEsp.vests = [d boolForKey:@"lv"];
        lootEsp.metro_items = [d boolForKey:@"lm"];
        lootEsp.rare_only = [d boolForKey:@"lr"];
        lootEsp.max_distance = [d floatForKey:@"lmd"];

        if (aim.fov_size == 0) aim.fov_size = 120;
        if (aim.max_distance == 0) aim.max_distance = 300;
        if (aim.silent_distance == 0) aim.silent_distance = 300;
        if (aim.smooth == 0) aim.smooth = 2.5f;
        if (aim.silent_fov == 0) aim.silent_fov = 90;
        if (aim.silent_smooth == 0) aim.silent_smooth = 1.0f;
        if (vis.indicator_size == 0) vis.indicator_size = 20;
        if (vis.indicator_width == 0) vis.indicator_width = 50;
        if (vis.indicator_distance == 0) vis.indicator_distance = 180;
        if (vis.line_width == 0) vis.line_width = 1.5f;
        if (itemEsp.max_distance == 0) itemEsp.max_distance = 200;
        if (lootEsp.max_distance == 0) lootEsp.max_distance = 150;

        if (g_HandModeEnabled) {
            SetHandModeActive(true);
        }
        ActivateAntiBanGuards();
        ApplyHideRecordState();
    } @catch (...) {}
}

void RenderESP(AHUD* hud, int w, int h) {
    @try {
        if (!IsKeyUnlocked()) return;
        if (!IsValidObject(hud) || !IsValidObject(hud->Canvas)) return;
        if (!IsValidObject(tslFont)) {
            GetFullWorld();
            if (!IsValidObject(tslFont)) return;
        }

        bool hideVisuals = g_HandModeEnabled || IsScreenCurrentlyCaptured();

        if (!hideVisuals) {
            if (aim.show_fov) DrawFOVCircle(hud, w / 2, h / 2, aim.fov_size, FLinearColor(1, 1, 1, 0.3f));
            if (aim.silent_show_fov) DrawFOVCircle(hud, w / 2, h / 2, aim.silent_fov, FLinearColor(1, 1, 1, 0.3f));
        }

        auto s = reinterpret_cast<UGameplayStatics*>(UGameplayStatics::StaticClass());
        auto world = GetFullWorld();
        if (!IsValidObject(s) || !IsValidObject(world)) return;

        ASTExtraPlayerController* pc = nullptr;
        if (IsValidObject(world->NetDriver) && IsValidObject(world->NetDriver->ServerConnection)) {
            pc = reinterpret_cast<ASTExtraPlayerController*>(world->NetDriver->ServerConnection->PlayerController);
        }
        if (!IsValidObject(pc)) return;

        std::vector<ASTExtraPlayerCharacter*> pl;
        GetAllActorsInGame(pl);
        ASTExtraPlayerCharacter* lp = nullptr;
        for (auto p : pl) {
            if (IsValidObject(p) && p->PlayerKey == pc->PlayerKey) {
                lp = p;
                break;
            }
        }
        if (!IsValidObject(lp)) return;

        g_LocalPlayer = lp;
        g_PlayerController = pc;
        ApplyModFeatures(hud, w, h, lp, pc, s);
        bool hasWeapon = HasWeaponEquipped();

        auto wm = lp->WeaponManagerComponent;
        if (IsValidObject(wm) && aim.silent) {
            int slotVal = (int)wm->GetCurrentUsingPropSlot().GetValue();
            if (slotVal >= 1 && slotVal <= 3) {
                auto cw = reinterpret_cast<ASTExtraShootWeapon*>(wm->CurrentWeaponReplicated);
                if (IsValidObject(cw)) {
                    if (IsValidObject(cw->ShootWeaponComponent)) {
                        void** vt = *reinterpret_cast<void***>(cw->ShootWeaponComponent);
                        WriteVtableSlot(vt, 174, reinterpret_cast<void*>(HookedShootEvent), reinterpret_cast<void**>(&orig_shoot_event));
                    }
                    if (cw->IsA(ASTExtraWeapon::StaticClass())) {
                        void** vt2 = *reinterpret_cast<void***>(cw);
                        WriteVtableSlot(vt2, 235, reinterpret_cast<void*>(HookedThrowGrenade), reinterpret_cast<void**>(&orig_throw_grenade));
                        WriteVtableSlot(vt2, 236, reinterpret_cast<void*>(HookedShootUnderbarrel), reinterpret_cast<void**>(&orig_shoot_underbarrel));
                    }
                }
            }
        }

        if (!hideVisuals) {
            if (vis.self_skeleton) DrawSkeleton(hud, lp, pc, s, FLinearColor(1, 1, 1, 0.5f));

            std::vector<ASTExtraGrenadeBase*> grens;
            GetAllActorsInGame(grens);
            for (auto g : grens) {
                if (!IsValidObject(g) || g->bHidden || !g->HasBeenThrowedOut()) continue;
                float gDist = g->GetDistanceTo(lp) / 100.f;
                FVector2D sp;
                if (!s->ProjectWorldToScreen(pc, g->K2_GetActorLocation(), false, &sp)) continue;
                int gid = g->ItemDefineID.TypeSpecificID;
                std::wstring gnm = (gid == 602002 || gid == 602009) ? L"smoke" : (gid == 602003 || gid == 602010) ? L"fire" : (gid == 602004 || gid == 602005 || gid == 602001) ? L"nade" : (gid == 602006) ? L"c4" : L"grenade";

                if (aim.grenade_warning && gDist <= 15.f) {
                    if (gDist < 10.f) {
                        if (IsWritablePtr(&tslFont->LegacyFontSize)) tslFont->LegacyFontSize = 22;
                        std::wstring nearStr = gnm + L" near";
                        DrawText(hud, FString(nearStr.c_str()), FVector2D(w / 2, h - 40), FLinearColor(1, 1, 1, 1), true);
                    }
                    if (IsWritablePtr(&tslFont->LegacyFontSize)) tslFont->LegacyFontSize = 11;
                    DrawText(hud, FString(gnm.c_str()), FVector2D(sp.X, sp.Y - 18), FLinearColor(1, 1, 1, 1), true);
                    DrawFOVCircle(hud, sp.X, sp.Y, 12, FLinearColor(1, 1, 1, 0.6f));
                }

                if (gDist <= lootEsp.max_distance) {
                    if (IsWritablePtr(&tslFont->LegacyFontSize)) tslFont->LegacyFontSize = 10;
                    DrawFOVCircle(hud, sp.X, sp.Y, 15, FLinearColor(1, 1, 1, 0.8f));
                    std::wstring grenLabel = gnm + L" " + std::to_wstring((int)gDist) + L"m";
                    DrawText(hud, FString(grenLabel.c_str()), FVector2D(sp.X, sp.Y + 18), FLinearColor(1, 1, 1, 1), true);
                }
            }

            enemyCount = 0;
            for (auto e : pl) {
                if (!IsValidObject(e) || (!vis.draw_bots && e->bEnsure) || e->PlayerKey == lp->PlayerKey || e->TeamID == lp->TeamID || e->bDead || e->bHidden) continue;
                enemyCount++;
                float dist = e->GetDistanceTo(lp) / 100.f;
                if (dist > 400 || !IsValidObject(e->Mesh) || !IsValidObject(e->RootComponent)) continue;
                bool visb = pc->LineOfSightTo(e, FVector(0, 0, 0), true);
                float hpMax = (e->HealthMax > 0.f) ? e->HealthMax : 100.f;
                float hp = e->Health / hpMax;
                FLinearColor hpCol = visb ? (hp > 0.6f ? FLinearColor(0, 1, 0, 1) : (hp > 0.3f ? FLinearColor(1, 1, 0, 1) : FLinearColor(1, 0, 0, 1))) : FLinearColor(1, 1, 1, 1);
                FVector head = e->GetBonePos("Head", FVector(0, 0, 0));
                FVector foot = e->GetBonePos("foot_l", FVector(0, 0, 0));
                head.Z += 10;
                FVector2D hs, fs;
                if (s->ProjectWorldToScreen(pc, head, false, &hs) && s->ProjectWorldToScreen(pc, foot, false, &fs)) {
                    float bh = fabsf(hs.Y - fs.Y);
                    if (bh < 1) continue;
                    float bw = bh * 0.52f;
                    float bx = hs.X - bw / 2;
                    float by = hs.Y;
                    FLinearColor skelCol = FLinearColor(vis.skeleton_color[0], vis.skeleton_color[1], vis.skeleton_color[2], vis.skeleton_color[3]);
                    if (!visb) skelCol = FLinearColor(0.35f, 0.35f, 0.35f, 1);
                    if (vis.skeleton) DrawSkeleton(hud, e, pc, s, skelCol);
                    if (vis.health) {
                        float barW = 40, barH = 5;
                        DrawLine(hud, FVector2D(hs.X - barW / 2 - 1, by - 12), FVector2D(hs.X + barW / 2 + 1, by - 12), barH + 2, FLinearColor(0, 0, 0, 1));
                        if (hp > 0) DrawLine(hud, FVector2D(hs.X - barW / 2, by - 12), FVector2D(hs.X - barW / 2 + barW * hp, by - 12), barH, hpCol);
                    }
                    if (vis.snapline) DrawLine(hud, FVector2D(w / 2, 135), FVector2D(hs.X, by - 20), vis.line_width, FLinearColor(vis.snapline_color[0], vis.snapline_color[1], vis.snapline_color[2], vis.snapline_color[3]));
                    if (vis.boxes) {
                        float lw = vis.line_width;
                        float bo = lw * 1.5f;
                        FLinearColor bc = FLinearColor(vis.box_color[0], vis.box_color[1], vis.box_color[2], vis.box_color[3]);
                        DrawLine(hud, FVector2D(bx - bo, by - bo), FVector2D(bx + bw + bo, by - bo), bo, FLinearColor(0, 0, 0, 1));
                        DrawLine(hud, FVector2D(bx - bo, by + bh + bo), FVector2D(bx + bw + bo, by + bh + bo), bo, FLinearColor(0, 0, 0, 1));
                        DrawLine(hud, FVector2D(bx - bo, by - bo), FVector2D(bx - bo, by + bh + bo), bo, FLinearColor(0, 0, 0, 1));
                        DrawLine(hud, FVector2D(bx + bw + bo, by - bo), FVector2D(bx + bw + bo, by + bh + bo), bo, FLinearColor(0, 0, 0, 1));
                        DrawLine(hud, FVector2D(bx, by), FVector2D(bx + bw, by), lw, bc);
                        DrawLine(hud, FVector2D(bx, by + bh), FVector2D(bx + bw, by + bh), lw, bc);
                        DrawLine(hud, FVector2D(bx, by), FVector2D(bx, by + bh), lw, bc);
                        DrawLine(hud, FVector2D(bx + bw, by), FVector2D(bx + bw, by + bh), lw, bc);
                    }
                    if (vis.names) {
                        if (IsWritablePtr(&tslFont->LegacyFontSize)) tslFont->LegacyFontSize = 13;
                        std::wstring nm = ExtractPlayerWideName(e);
                        DrawText(hud, FString(nm.c_str()), FVector2D(hs.X, by + bh + 4), FLinearColor(1, 1, 1, 1), true);
                    }
                    if (vis.distance) {
                        if (IsWritablePtr(&tslFont->LegacyFontSize)) tslFont->LegacyFontSize = 11;
                        std::wstring distStr = std::to_wstring((int)dist) + L"m";
                        DrawText(hud, FString(distStr.c_str()), FVector2D(hs.X, by + bh + 18), FLinearColor(1, 1, 1, 1), true);
                    }
                }
                if (vis.indicators && IsValidObject(pc->PlayerCameraManager)) {
                    FVector ePos = e->K2_GetActorLocation();
                    FVector lPos = lp->K2_GetActorLocation();
                    FVector dir = ePos - lPos;
                    float yaw = atan2f(dir.Y, dir.X);
                    float a = yaw - pc->PlayerCameraManager->CameraCache.POV.Rotation.Yaw * 0.0174533f;
                    float x = w / 2 + vis.indicator_distance * sinf(a);
                    float y = h / 2 - vis.indicator_distance * cosf(a);
                    float isz = vis.indicator_size;
                    x = std::clamp<float>(x, isz + 10, w - isz - 10);
                    y = std::clamp<float>(y, isz + 10, h - isz - 10);
                    float angleToCenter = atan2f(y - h / 2, x - w / 2);
                    DrawTriangleIndicatorCanvas(hud, x, y, isz, vis.indicator_width, angleToCenter, FLinearColor(vis.indicator_color[0], vis.indicator_color[1], vis.indicator_color[2], vis.indicator_color[3]), vis.indicator_fill);
                    if (IsWritablePtr(&tslFont->LegacyFontSize)) tslFont->LegacyFontSize = 12;
                    std::wstring indDistStr = std::to_wstring((int)dist) + L"m";
                    DrawText(hud, FString(indDistStr.c_str()), FVector2D(x, y + isz + 4), FLinearColor(1, 1, 1, 1), true);
                }
            }

            if (itemEsp.vehicles) {
                std::vector<ASTExtraVehicleBase*> vehs;
                GetAllActorsInGame(vehs);
                for (auto v : vehs) {
                    if (!IsValidObject(v) || v->bHidden || v->GetDistanceTo(lp) / 100.f > itemEsp.max_distance) continue;
                    FVector2D sp;
                    if (!s->ProjectWorldToScreen(pc, v->K2_GetActorLocation(), false, &sp)) continue;
                    float vhp = UAIUtilsLibrary::GetVehicleHP(v);
                    float vhpmax = UAIUtilsLibrary::GetVehicleHPMax(v);
                    float hpRatio = (vhpmax > 0) ? (vhp / vhpmax) : 1.f;
                    if (hpRatio < 0) hpRatio = 0;
                    float barW = 40, barH = 5;
                    if (IsWritablePtr(&tslFont->LegacyFontSize)) tslFont->LegacyFontSize = 10;
                    DrawLine(hud, FVector2D(sp.X - barW / 2, sp.Y - 18), FVector2D(sp.X + barW / 2, sp.Y - 18), barH + 2, FLinearColor(0, 0, 0, 1));
                    if (hpRatio > 0) DrawLine(hud, FVector2D(sp.X - barW / 2, sp.Y - 18), FVector2D(sp.X - barW / 2 + barW * hpRatio, sp.Y - 18), barH, FLinearColor(0, 1, 0, 1));
                    std::wstring vehDistStr = std::to_wstring((int)(v->GetDistanceTo(lp) / 100.f)) + L"m";
                    DrawText(hud, FString(vehDistStr.c_str()), FVector2D(sp.X, sp.Y - 11), FLinearColor(1, 1, 1, 1), true);
                }
            }

            if (itemEsp.metro_chests) {
                float msq = lootEsp.max_distance * 100;
                std::vector<APickUpListWrapperActor*> plw;
                GetAllActorsInGame(plw);
                for (auto a : plw) {
                    if (!IsValidObject(a) || a->bHidden) continue;
                    float dist = a->GetDistanceTo(lp);
                    if (dist > msq) continue;
                    FVector2D sp;
                    if (!s->ProjectWorldToScreen(pc, a->K2_GetActorLocation(), false, &sp)) continue;
                    float bh = 14, barW = 50, barH = 4;
                    float ratio = fmaxf(0, 1.0f - (dist / msq));
                    DrawLine(hud, FVector2D(sp.X - barW / 2, sp.Y + bh / 2 + 6), FVector2D(sp.X + barW / 2, sp.Y + bh / 2 + 6), barH + 2, FLinearColor(0, 0, 0, 1));
                    if (ratio > 0) DrawLine(hud, FVector2D(sp.X - barW / 2, sp.Y + bh / 2 + 6), FVector2D(sp.X - barW / 2 + barW * ratio, sp.Y + bh / 2 + 6), barH, FLinearColor(0.7f, 0.7f, 0.75f, 0.9f));
                }
            }

            if (lootEsp.enabled) {
                float msq = lootEsp.max_distance * 100;
                std::vector<APickUpWrapperActor*> ws;
                GetAllActorsInGame(ws);
                for (auto wActor : ws) {
                    if (!IsValidObject(wActor) || wActor->bHidden) continue;
                    float dist = wActor->GetDistanceTo(lp);
                    if (dist > msq) continue;
                    FVector2D sp;
                    if (!s->ProjectWorldToScreen(pc, wActor->K2_GetActorLocation(), false, &sp)) continue;
                    int id = wActor->DefineID.TypeSpecificID;
                    if (id == 0 || (lootEsp.rare_only && id < 106001 && id < 203004)) continue;
                    std::wstring nm = GetItemNameFromID(id);
                    bool show = (lootEsp.weapons && id >= 101001 && id < 200000) ||
                                (lootEsp.attachments && id >= 201001 && id < 203000) ||
                                (lootEsp.scopes && id >= 203001 && id < 204000) ||
                                (lootEsp.ammo && id >= 301001 && id < 400000) ||
                                (lootEsp.health && id >= 601001 && id < 602000) ||
                                (lootEsp.backpacks && (id >= 501001 && id <= 501006)) ||
                                (lootEsp.helmets && (id >= 502001 && id <= 502006)) ||
                                (lootEsp.vests && (id >= 503001 && id <= 503006)) ||
                                (lootEsp.metro_items && id >= 106001);
                    if (show) {
                        if (IsWritablePtr(&tslFont->LegacyFontSize)) tslFont->LegacyFontSize = 10;
                        DrawText(hud, FString(nm.c_str()), sp, FLinearColor(1, 1, 1, 1), true);
                        if (vis.distance) {
                            std::wstring lootDistStr = std::to_wstring((int)(dist / 100.f)) + L"m";
                            DrawText(hud, FString(lootDistStr.c_str()), FVector2D(sp.X, sp.Y + 12), FLinearColor(1, 1, 1, 1), true);
                        }
                    }
                }
            }

            if (IsWritablePtr(&tslFont->LegacyFontSize)) tslFont->LegacyFontSize = 26;
            std::wstring cntStr = std::to_wstring(enemyCount);
            DrawText(hud, FString(cntStr.c_str()), FVector2D(w / 2, 85), FLinearColor(1, 1, 1, 1), true);
            if (IsWritablePtr(&tslFont->LegacyFontSize)) tslFont->LegacyFontSize = 13;
        }

        if (ShouldRunAimbotNow(lp) && hasWeapon && IsValidObject(g_PlayerController)) {
            FRotator tr;
            ASTExtraPlayerCharacter* t = FindBestTarget(aim.fov_size, aim.max_distance, aim.target_bone, aim.vis_check, aim.closest_priority, tr);
            if (IsValidObject(t)) {
                bool visb = g_PlayerController->LineOfSightTo(t, FVector(0, 0, 0), true);
                const char* bn = aim.target_bone == 0 ? "Head" : (aim.target_bone == 1 ? "neck_01" : (aim.target_bone == 2 ? "spine_03" : "pelvis"));
                FVector tp = t->GetBonePos(bn, FVector(0, 0, 0));
                FVector camPos = GetCameraLocation(g_PlayerController);
                if (aim.prediction) PredictTarget(tp, t, camPos);
                FRotator targetRot = UKismetMathLibrary::Conv_VectorToRotator(tp - camPos);
                NormalizeAngles(targetRot);
                FVector2D ts;
                if (!hideVisuals && visb && s->ProjectWorldToScreen(g_PlayerController, tp, false, &ts)) {
                    DrawLine(hud, FVector2D(w / 2, h / 2), ts, vis.line_width, FLinearColor(vis.snapline_color[0], vis.snapline_color[1], vis.snapline_color[2], vis.snapline_color[3]));
                }
                if (visb && IsValidObject(g_PlayerController->PlayerCameraManager)) {
                    FRotator camRot = g_PlayerController->PlayerCameraManager->CameraCache.POV.Rotation;
                    float pitchDiff = targetRot.Pitch - camRot.Pitch;
                    float yawDiff = targetRot.Yaw - camRot.Yaw;
                    while (yawDiff > 180) yawDiff -= 360;
                    while (yawDiff < -180) yawDiff += 360;
                    float sVal = fmaxf(aim.smooth, 1.0f);
                    g_LocalPlayer->AddControllerYawInput(yawDiff / sVal);
                    g_LocalPlayer->AddControllerPitchInput(pitchDiff / sVal);
                }
            }
        }

        if (!hideVisuals && aim.silent && IsValidObject(g_LocalPlayer) && IsValidObject(g_PlayerController)) {
            FRotator tr;
            ASTExtraPlayerCharacter* st = FindBestTarget(aim.silent_fov, aim.silent_distance, aim.silent_bone, aim.silent_vis_check, aim.closest_priority, tr);
            if (IsValidObject(st) && g_PlayerController->LineOfSightTo(st, FVector(0, 0, 0), true)) {
                const char* bn = aim.silent_bone == 0 ? "Head" : (aim.silent_bone == 1 ? "neck_01" : (aim.silent_bone == 2 ? "spine_03" : "pelvis"));
                FVector tp = st->GetBonePos(bn, FVector(0, 0, 0));
                FVector2D ts;
                if (s->ProjectWorldToScreen(g_PlayerController, tp, false, &ts)) {
                    DrawLine(hud, FVector2D(w / 2, h / 2), ts, 1.f, FLinearColor(vis.silent_color[0], vis.silent_color[1], vis.silent_color[2], vis.silent_color[3]));
                }
            }
        }
    } @catch (...) {}
}

void HookedProcessEvent(UObject* o, UFunction* f, void* a) {
    void* origFn = nullptr;
    @try {
        if (IsValidObject(o)) {
            void** vt = *reinterpret_cast<void***>(o);
            uintptr_t vtAddr = reinterpret_cast<uintptr_t>(vt);
            auto it = g_OrigProcessEventMap.find(vtAddr);
            if (it != g_OrigProcessEventMap.end() && IsValidPtr(it->second)) {
                origFn = it->second;
            }
        }
        if (!origFn && IsValidPtr((void*)orig_process_event)) {
            origFn = (void*)orig_process_event;
        }

        if (!g_OverlayAttached) {
            EnsureOverlayAttachedToScreen();
        }
        if (IsValidObject(o) && IsValidObject(f)) {
            std::string fn = f->GetFullName();
            if (IsAntiBanBlockedName(fn)) {
                return;
            }
            if (fn.find(ENCRYPT("Function Engine.HUD.ReceiveDrawHUD")) != std::string::npos) {
                auto h = reinterpret_cast<AHUD*>(o);
                auto p = reinterpret_cast<AHUD_ReceiveDrawHUD_Params*>(a);
                if (IsValidObject(h) && IsValidPtr(p)) {
                    RenderESP(h, p->SizeX, p->SizeY);
                }
            }
        }
        if (origFn) {
            reinterpret_cast<void (*)(UObject*, UFunction*, void*)>(origFn)(o, f, a);
        }
    } @catch (...) {
        if (origFn) {
            reinterpret_cast<void (*)(UObject*, UFunction*, void*)>(origFn)(o, f, a);
        }
    }
}

void InstallHooks() {
    @try {
        EnsureOverlayAttachedToScreen();
        ActivateAntiBanGuards();
        FUObjectArray* objArr = UObject::GUObjectArray;
        if (!IsValidObject(objArr)) return;
        auto objs = objArr->ObjObjects;
        int cnt = objs.Num();
        if (cnt <= 0 || cnt > 2000000) return;

        for (int i = 0; i < cnt; i++) {
            @try {
                UObject* o = objs.GetByIndex(i);
                if (IsValidObject(o) && (o->IsA(AHUD::StaticClass()) || o->IsA(ASTExtraPlayerController::StaticClass()))) {
                    void** vt = *reinterpret_cast<void***>(o);
                    uintptr_t vtAddr = reinterpret_cast<uintptr_t>(vt);
                    if (IsValidPtr(vt) && g_HookedVtables.find(vtAddr) == g_HookedVtables.end()) {
                        void* prevFn = nullptr;
                        if (WriteVtableSlot(vt, 76, reinterpret_cast<void*>(HookedProcessEvent), &prevFn)) {
                            g_HookedVtables.insert(vtAddr);
                            if (IsValidPtr(prevFn)) {
                                g_OrigProcessEventMap[vtAddr] = prevFn;
                                if (!orig_process_event) {
                                    orig_process_event = reinterpret_cast<void (*)(UObject*, UFunction*, void*)>(prevFn);
                                }
                            }
                        }
                    }
                }
            } @catch (...) {}
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 15 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            InstallHooks();
        });
    } @catch (...) {}
}

@implementation ImGuiDrawView

+ (void)load {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        LoadSettings();
        EnsureOverlayAttachedToScreen();
    });
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        usleep(500000);
        while (!IsValidPtr(FName::GNames)) {
            FName::GNames = GetGlobalNames();
            usleep(100000);
        }
        while (!IsValidObject(UObject::GUObjectArray)) {
            long objVal = GetGlobalObjectsOffset();
            if (objVal != 0) {
                UObject::GUObjectArray = reinterpret_cast<FUObjectArray*>(objVal);
            }
            usleep(100000);
        }
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            InstallHooks();
        });
    });
}

+ (void)showChange:(BOOL)o {
    menu_open = o;
    if (o) {
        g_KeyAuthenticated = true;
        IsLogin = true;
    }
}
+ (BOOL)isMenuShowing { return menu_open; }

- (instancetype)init {
    self = [super init];
    if (self) {
        _device = MTLCreateSystemDefaultDevice();
        _commandQueue = [_device newCommandQueue];
        IMGUI_CHECKVERSION();
        ImGui::CreateContext();
        ImGuiIO& io = ImGui::GetIO();
        io.Fonts->AddFontFromMemoryTTF(museo500_binary, sizeof(museo500_binary), 14);
        static const ImWchar icon_ranges[] = {ICON_MIN_FA, ICON_MAX_FA, 0};
        ImFontConfig icons_config;
        icons_config.MergeMode = true;
        icons_config.PixelSnapH = true;
        io.Fonts->AddFontFromMemoryTTF(&font_awesome_binary, sizeof(font_awesome_binary), 13, &icons_config, icon_ranges);
        io.Fonts->AddFontFromMemoryTTF(museo900_binary, sizeof(museo900_binary), 28);
        ImGui::StyleColorsDark();
        ImGui::GetStyle().ScaleAllSizes(0.85f);
        ApplyDarkIOSPalette(ImGui::GetStyle());
        ImGui_ImplMetal_Init(_device);
        EnsureDarkIOSLogoLoaded(_device);
    }
    return self;
}

- (void)loadView {
    CGRect b = [UIScreen mainScreen].bounds;
    self.view = [[MTKView alloc] initWithFrame:CGRectMake(0, 0, b.size.width, b.size.height)];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.mtkView = (MTKView*)self.view;
    self.mtkView.device = self.device;
    self.mtkView.delegate = self;
    self.mtkView.clearColor = MTLClearColorMake(0, 0, 0, 0);
    self.mtkView.backgroundColor = [UIColor clearColor];
}

- (void)updateIOWithTouchEvent:(UIEvent*)e {
    UITouch* t = e.allTouches.anyObject;
    CGPoint p = [t locationInView:self.view];
    ImGuiIO& io = ImGui::GetIO();
    io.MousePos = ImVec2(p.x, p.y);
    BOOL act = NO;
    for (UITouch* touch in e.allTouches) {
        if (touch.phase != UITouchPhaseEnded && touch.phase != UITouchPhaseCancelled) {
            act = YES;
            break;
        }
    }
    io.MouseDown[0] = act;
}
- (void)touchesBegan:(NSSet<UITouch*>*)t withEvent:(UIEvent*)e { [self updateIOWithTouchEvent:e]; }
- (void)touchesMoved:(NSSet<UITouch*>*)t withEvent:(UIEvent*)e { [self updateIOWithTouchEvent:e]; }
- (void)touchesCancelled:(NSSet<UITouch*>*)t withEvent:(UIEvent*)e { [self updateIOWithTouchEvent:e]; }
- (void)touchesEnded:(NSSet<UITouch*>*)t withEvent:(UIEvent*)e { [self updateIOWithTouchEvent:e]; }

- (void)drawInMTKView:(MTKView*)view {
    @try {
        UIWindow* hostWin = FindActiveGameWindow();
        if (hostWin) {
            [[DARKIOSGestureHelper shared] attachToWindow:hostWin];
        }

        ImGuiIO& io = ImGui::GetIO();
        io.DisplaySize.x = view.bounds.size.width;
        io.DisplaySize.y = view.bounds.size.height;
        CGFloat sc = (view.window && view.window.screen) ? view.window.screen.nativeScale : [UIScreen mainScreen].nativeScale;
        io.DisplayFramebufferScale = ImVec2(sc, sc);
        io.DeltaTime = 1.0f / 60.0f;

        ApplyDarkIOSPalette(ImGui::GetStyle());

        ImU32 mainFill  = IM_COL32(10, 10, 12, 246);
        ImU32 sideFill  = IM_COL32(16, 16, 20, 250);
        ImU32 fgColor   = IM_COL32(248, 248, 250, 255);
        ImU32 lineColor = IM_COL32(56, 56, 66, 204);

        BOOL unlocked = IsKeyUnlocked();
        BOOL showWM = (unlocked && g_WatermarkEnabled && !g_HandModeEnabled) ? YES : NO;
        BOOL interactive = (unlocked && (menu_open || g_SettingsWinOpen || showWM)) ? YES : NO;
        [self.view setUserInteractionEnabled:interactive];

        if (!g_DarkIOSLogoTex && _device) {
            EnsureDarkIOSLogoLoaded(_device);
        }

        id<MTLCommandBuffer> cb = [self.commandQueue commandBuffer];
        MTLRenderPassDescriptor* rpd = view.currentRenderPassDescriptor;
        if (cb && rpd) {
            id<MTLRenderCommandEncoder> re = [cb renderCommandEncoderWithDescriptor:rpd];
            if (re) {
                [re pushDebugGroup:@"ImGui"];
                ImGui_ImplMetal_NewFrame(rpd);
                ImGui::NewFrame();

                g_WatermarkHitRect = CGRectZero;
                g_MenuWindowRect = CGRectZero;
                g_SettingsWindowRect = CGRectZero;

                if (unlocked && menu_open) {
                    PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(0, 0));
                    ImGui::SetNextWindowSize(ImVec2(g_MenuWidth, g_MenuHeight), ImGuiCond_Always);
                    ImGui::SetNextWindowPos(ImVec2((io.DisplaySize.x - g_MenuWidth) * 0.5f, (io.DisplaySize.y - g_MenuHeight) * 0.5f), ImGuiCond_FirstUseEver);
                    ImGui::Begin(ENCRYPT("DARK IOS"), NULL, ImGuiWindowFlags_NoDecoration | ImGuiWindowFlags_NoBackground);
                    auto window = GetCurrentWindow();
                    auto draw = window->DrawList;
                    auto pos = window->Pos;
                    auto size = window->Size;
                    g_MenuWindowRect = CGRectMake(pos.x, pos.y, size.x, size.y);
                    gui.m_anim = ImLerp(gui.m_anim, 1.f, 0.045f);

                    draw->AddRectFilled(pos, pos + size, mainFill, 10.0f);
                    draw->AddRectFilled(pos, pos + ImVec2(170.0f, size.y), sideFill, 10.0f);

                    if (io.Fonts->Fonts.Size > 1 && io.Fonts->Fonts[1]) {
                        ImFont* tf = io.Fonts->Fonts[1];
                        draw->AddText(tf, tf->FontSize, pos + ImVec2(170 / 2 - tf->CalcTextSizeA(tf->FontSize, FLT_MAX, 0, ENCRYPT("DARK IOS")).x / 2, 20), fgColor, ENCRYPT("DARK IOS"));
                    }

                    draw->AddLine(pos + ImVec2(0, size.y - 50), pos + ImVec2(170, size.y - 50), lineColor, 1.0f);
                    draw->AddText(pos + ImVec2(32, size.y - 40), fgColor, ENCRYPT("@dylibsafe"));
                    draw->AddText(pos + ImVec2(32, size.y - 25), GetColorU32(ImGuiCol_TextDisabled), ENCRYPT("till:"));
                    draw->AddText(pos + ImVec2(32 + CalcTextSize(ENCRYPT("till: ")).x, size.y - 25), fgColor, g_KeyTillText);

                    SetCursorPos(ImVec2(10, 70));
                    BeginChild("##tabs", ImVec2(150, size.y - 120));
                    gui.group_title(ENCRYPT("Aimbot"));
                    if (gui.tab(ICON_FA_CROSSHAIRS, ENCRYPT("Aim Bot"), gui.m_tab == 0) && gui.m_tab != 0) gui.m_tab = 0;
                    if (gui.tab(ICON_FA_GHOST, ENCRYPT("Advanced"), gui.m_tab == 1) && gui.m_tab != 1) gui.m_tab = 1;
                    if (gui.tab(ICON_FA_MOUSE, ENCRYPT("Legit Bot"), gui.m_tab == 2) && gui.m_tab != 2) gui.m_tab = 2;
                    Spacing(), Spacing(), Spacing();
                    gui.group_title(ENCRYPT("Visuals"));
                    if (gui.tab(ICON_FA_USER, ENCRYPT("Players"), gui.m_tab == 3) && gui.m_tab != 3) gui.m_tab = 3;
                    if (gui.tab(ICON_FA_PALLET, ENCRYPT("World"), gui.m_tab == 4) && gui.m_tab != 4) gui.m_tab = 4;
                    Spacing(), Spacing(), Spacing();
                    gui.group_title(ENCRYPT("Miscellaneous"));
                    if (gui.tab(ICON_FA_HAMMER, ENCRYPT("Main"), gui.m_tab == 5) && gui.m_tab != 5) gui.m_tab = 5;
                    if (gui.tab(ICON_FA_CODE, ENCRYPT("Scripts"), gui.m_tab == 6) && gui.m_tab != 6) gui.m_tab = 6;
                    EndChild();

                    SetCursorPos(ImVec2(190, 20));
                    if (Button(ICON_FA_SAVE " Save", ImVec2(95, 25))) {
                        SaveSettings();
                    }

                    float cogX = size.x - 40.0f;
                    float searchBtnX = cogX - 30.0f;

                    if (g_SearchOpen) {
                        float boxW = std::max<float>(120.0f, searchBtnX - 300.0f);
                        float boxX = searchBtnX - boxW - 6.0f;
                        SetCursorPos(ImVec2(boxX, 19.0f));
                        PushItemWidth(boxW);
                        InputTextWithHint(ENCRYPT("##search_input"), ENCRYPT("Search..."), g_SearchBuf, sizeof(g_SearchBuf));
                        PopItemWidth();
                    }

                    SetCursorPos(ImVec2(searchBtnX, 20.0f));
                    PushStyleColor(ImGuiCol_Button, ImVec4(0, 0, 0, 0));
                    PushStyleColor(ImGuiCol_ButtonHovered, ImVec4(0.18f, 0.18f, 0.22f, 0.6f));
                    PushStyleColor(ImGuiCol_ButtonActive, ImVec4(0.25f, 0.25f, 0.30f, 0.8f));
                    if (Button(ICON_FA_SEARCH, ImVec2(25, 25))) {
                        g_SearchOpen = !g_SearchOpen;
                        if (!g_SearchOpen) {
                            g_SearchBuf[0] = '\0';
                        }
                    }
                    SetCursorPos(ImVec2(cogX, 20.0f));
                    if (Button(ICON_FA_COG, ImVec2(25, 25))) {
                        g_SettingsWinOpen = !g_SettingsWinOpen;
                    }
                    PopStyleColor(3);

                    PushStyleVar(ImGuiStyleVar_ItemSpacing, ImVec2(8, 8));
                    SetCursorPos(ImVec2(185, 81 - (5 * gui.m_anim)));
                    float childHeight = size.y - 110;
                    BeginChild("##childs", ImVec2(size.x - 200, childHeight), false, 0);
                    float groupWidth = GetWindowWidth() / 2 - GetStyle().ItemSpacing.x / 2;
                    float fullHeight = GetWindowHeight();
                    float halfHeight = GetWindowHeight() / 2 - 10;
                    float smallHeight = GetWindowHeight() * 0.7f;

                    if (g_SearchOpen && g_SearchBuf[0] != '\0') {
                        gui.group_box(ENCRYPT("Search Results"), ImVec2(GetWindowWidth(), fullHeight)); {
                            int found = 0;
                            if (MatchSearchQuery("hide record", g_SearchBuf)) {
                                if (ImGui::Checkbox("hide record", &g_HideRecordEnabled)) {
                                    ApplyHideRecordState();
                                    SaveSettings();
                                }
                                found++;
                            }
                            if (MatchSearchQuery("hand mode", g_SearchBuf)) {
                                bool hm = g_HandModeEnabled;
                                if (ImGui::Checkbox("hand mode", &hm)) {
                                    SetHandModeActive(hm);
                                    SaveSettings();
                                }
                                found++;
                            }
                            if (MatchSearchQuery("enable aimbot", g_SearchBuf)) { ImGui::Checkbox("enable aimbot", &aim.enabled); found++; }
                            if (MatchSearchQuery("show fov", g_SearchBuf)) { ImGui::Checkbox("show fov", &aim.show_fov); found++; }
                            if (MatchSearchQuery("visible check", g_SearchBuf)) { ImGui::Checkbox("visible check", &aim.vis_check); found++; }
                            if (MatchSearchQuery("fov size", g_SearchBuf)) { ImGui::SliderFloat("fov size", &aim.fov_size, 0, 500, "%.0f"); found++; }
                            if (MatchSearchQuery("distance", g_SearchBuf)) { ImGui::SliderFloat("distance", &aim.max_distance, 0, 400, "%.0f"); found++; }
                            if (MatchSearchQuery("smooth", g_SearchBuf)) { ImGui::SliderFloat("smooth", &aim.smooth, 1, 10, "%.1f"); found++; }
                            if (MatchSearchQuery("prediction", g_SearchBuf)) { ImGui::Checkbox("prediction", &aim.prediction); found++; }
                            if (MatchSearchQuery("bone", g_SearchBuf)) { const char* b[] = {"head", "neck", "chest", "pelvis"}; ImGui::Combo("bone", &aim.target_bone, b, 4); found++; }
                            if (MatchSearchQuery("trigger", g_SearchBuf)) { const char* m[] = {"always", "on fire", "on ads", "both"}; ImGui::Combo("trigger", &aim.trigger_mode, m, 4); found++; }
                            if (MatchSearchQuery("enable silent", g_SearchBuf)) { ImGui::Checkbox("enable silent", &aim.silent); found++; }
                            if (MatchSearchQuery("show silent fov", g_SearchBuf)) { ImGui::Checkbox("show silent fov", &aim.silent_show_fov); found++; }
                            if (MatchSearchQuery("silent fov", g_SearchBuf)) { ImGui::SliderFloat("silent fov", &aim.silent_fov, 0, 500, "%.0f"); found++; }
                            if (MatchSearchQuery("silent distance", g_SearchBuf)) { ImGui::SliderFloat("silent distance", &aim.silent_distance, 0, 400, "%.0f"); found++; }
                            if (MatchSearchQuery("grenade warning", g_SearchBuf)) { ImGui::Checkbox("grenade warning", &aim.grenade_warning); found++; }
                            if (MatchSearchQuery("vehicle aim", g_SearchBuf)) { ImGui::Checkbox("vehicle aim", &aim.vehicle_aim); found++; }
                            if (MatchSearchQuery("closest priority", g_SearchBuf)) { ImGui::Checkbox("closest priority", &aim.closest_priority); found++; }
                            if (MatchSearchQuery("box", g_SearchBuf)) { ImGui::Checkbox("box", &vis.boxes); found++; }
                            if (MatchSearchQuery("health", g_SearchBuf)) { ImGui::Checkbox("health", &vis.health); found++; }
                            if (MatchSearchQuery("skeleton", g_SearchBuf)) { ImGui::Checkbox("skeleton", &vis.skeleton); found++; }
                            if (MatchSearchQuery("name", g_SearchBuf)) { ImGui::Checkbox("name", &vis.names); found++; }
                            if (MatchSearchQuery("snapline", g_SearchBuf)) { ImGui::Checkbox("snapline", &vis.snapline); found++; }
                            if (MatchSearchQuery("indicators", g_SearchBuf)) { ImGui::Checkbox("indicators", &vis.indicators); found++; }
                            if (MatchSearchQuery("vehicles", g_SearchBuf)) { ImGui::Checkbox("vehicles", &itemEsp.vehicles); found++; }
                            if (MatchSearchQuery("enable loot", g_SearchBuf)) { ImGui::Checkbox("enable loot", &lootEsp.enabled); found++; }
                            if (MatchSearchQuery("car fly", g_SearchBuf)) { ImGui::Checkbox("Car Fly", &mod_car_fly); found++; }
                            if (MatchSearchQuery("no recoil", g_SearchBuf)) { ImGui::Checkbox("No Recoil", &mod_no_recoil); found++; }
                            if (MatchSearchQuery("fly player", g_SearchBuf)) { ImGui::Checkbox("Fly Player", &mod_fly_player); found++; }
                            if (found == 0) {
                                ImGui::TextUnformatted("No matching feature");
                            }
                        } gui.end_group_box();
                    } else {
                        switch (gui.m_tab) {
                            case 0:
                                gui.group_box(ENCRYPT("Aim Bot"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::Checkbox(ENCRYPT("enable aimbot"), &aim.enabled);
                                    ImGui::Checkbox(ENCRYPT("show fov"), &aim.show_fov);
                                    ImGui::Checkbox(ENCRYPT("visible check"), &aim.vis_check);
                                    ImGui::SliderFloat(ENCRYPT("fov size"), &aim.fov_size, 0, 500, "%.0f");
                                    ImGui::SliderFloat(ENCRYPT("distance"), &aim.max_distance, 0, 400, "%.0f");
                                } gui.end_group_box();
                                SameLine();
                                gui.group_box(ENCRYPT("Smooth"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::SliderFloat(ENCRYPT("smooth"), &aim.smooth, 1, 10, "%.1f");
                                    ImGui::Checkbox(ENCRYPT("prediction"), &aim.prediction);
                                    const char* b[] = {ENCRYPT("head"), ENCRYPT("neck"), ENCRYPT("chest"), ENCRYPT("pelvis")};
                                    ImGui::Combo(ENCRYPT("bone"), &aim.target_bone, b, 4);
                                } gui.end_group_box();
                                gui.group_box(ENCRYPT("Trigger"), ImVec2(groupWidth, halfHeight)); {
                                    const char* m[] = {ENCRYPT("always"), ENCRYPT("on fire"), ENCRYPT("on ads"), ENCRYPT("both")};
                                    ImGui::Combo(ENCRYPT("trigger"), &aim.trigger_mode, m, 4);
                                } gui.end_group_box();
                                SameLine();
                                gui.group_box(ENCRYPT("Silent"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::Checkbox(ENCRYPT("enable silent"), &aim.silent);
                                    ImGui::Checkbox(ENCRYPT("show silent fov"), &aim.silent_show_fov);
                                    ImGui::SliderFloat(ENCRYPT("fov"), &aim.silent_fov, 0, 500, "%.0f");
                                    ImGui::SliderFloat(ENCRYPT("distance"), &aim.silent_distance, 0, 400, "%.0f");
                                    ImGui::Checkbox(ENCRYPT("visible check"), &aim.silent_vis_check);
                                } gui.end_group_box();
                                break;

                            case 1:
                                gui.group_box(ENCRYPT("Protection"), ImVec2(groupWidth, smallHeight)); {
                                    ImGui::Checkbox(ENCRYPT("anti ban guard"), &g_AntiBanEnabled);
                                    ImGui::Checkbox(ENCRYPT("grenade warning"), &aim.grenade_warning);
                                    ImGui::Checkbox(ENCRYPT("vehicle aim"), &aim.vehicle_aim);
                                    ImGui::Checkbox(ENCRYPT("closest priority"), &aim.closest_priority);
                                } gui.end_group_box();
                                SameLine();
                                gui.group_box(ENCRYPT("Colors"), ImVec2(groupWidth, smallHeight)); {
                                    ImGui::ColorEdit4(ENCRYPT("box"), vis.box_color, ALPHA);
                                    ImGui::ColorEdit4(ENCRYPT("skel"), vis.skeleton_color, ALPHA);
                                    ImGui::ColorEdit4(ENCRYPT("line"), vis.snapline_color, ALPHA);
                                    ImGui::ColorEdit4(ENCRYPT("ind"), vis.indicator_color, ALPHA);
                                    ImGui::ColorEdit4(ENCRYPT("silent"), vis.silent_color, ALPHA);
                                } gui.end_group_box();
                                break;

                            case 2:
                                gui.group_box(ENCRYPT("Legit Bot"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::SliderFloat(ENCRYPT("aim smooth"), &aim.smooth, 1, 10, "%.1f");
                                    ImGui::SliderFloat(ENCRYPT("aim fov"), &aim.fov_size, 0, 500, "%.0f");
                                } gui.end_group_box();
                                SameLine();
                                gui.group_box(ENCRYPT("Settings"), ImVec2(groupWidth, halfHeight)); {
                                    const char* lb[] = {ENCRYPT("head"), ENCRYPT("neck"), ENCRYPT("chest"), ENCRYPT("pelvis")};
                                    ImGui::Combo(ENCRYPT("aim bone"), &aim.target_bone, lb, 4);
                                } gui.end_group_box();
                                break;

                            case 3:
                                gui.group_box(ENCRYPT("Player ESP"), ImVec2(groupWidth, halfHeight)); {
                                    if (ImGui::Checkbox(ENCRYPT("hide record"), &g_HideRecordEnabled)) {
                                        ApplyHideRecordState();
                                        SaveSettings();
                                    }
                                    ImGui::Checkbox(ENCRYPT("box"), &vis.boxes);
                                    ImGui::Checkbox(ENCRYPT("health"), &vis.health);
                                    ImGui::Checkbox(ENCRYPT("skeleton"), &vis.skeleton);
                                    ImGui::Checkbox(ENCRYPT("name"), &vis.names);
                                    ImGui::Checkbox(ENCRYPT("distance"), &vis.distance);
                                    ImGui::Checkbox(ENCRYPT("snapline"), &vis.snapline);
                                } gui.end_group_box();
                                SameLine();
                                gui.group_box(ENCRYPT("Indicators"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::Checkbox(ENCRYPT("indicators"), &vis.indicators);
                                    if (vis.indicators) {
                                        ImGui::Checkbox(ENCRYPT("fill"), &vis.indicator_fill);
                                        ImGui::SliderFloat(ENCRYPT("size"), &vis.indicator_size, 5, 60, "%.0f");
                                        ImGui::SliderFloat(ENCRYPT("width"), &vis.indicator_width, 10, 100, "%.0f");
                                        ImGui::SliderFloat(ENCRYPT("dist"), &vis.indicator_distance, 50, 400, "%.0f");
                                    }
                                } gui.end_group_box();

                                gui.group_box(ENCRYPT("Other ESP"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::Checkbox(ENCRYPT("self skeleton"), &vis.self_skeleton);
                                    ImGui::Checkbox(ENCRYPT("draw bots"), &vis.draw_bots);
                                    ImGui::SliderFloat(ENCRYPT("line width"), &vis.line_width, 1.0f, 5.0f, "%.1f");
                                } gui.end_group_box();
                                SameLine();
                                gui.group_box(ENCRYPT("1. Weapon"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::Checkbox(ENCRYPT("AR Sniper"), &mod_ar_sniper);
                                    ImGui::Checkbox(ENCRYPT("Full Gun"), &mod_full_gun);
                                    ImGui::Checkbox(ENCRYPT("Gun God"), &mod_gun_god);
                                    ImGui::Checkbox(ENCRYPT("Gun UP"), &mod_gun_up);
                                    ImGui::Checkbox(ENCRYPT("Gun UP V2"), &mod_gun_up_v2);
                                    ImGui::Checkbox(ENCRYPT("No Recoil"), &mod_no_recoil);
                                    ImGui::Checkbox(ENCRYPT("Fast Weapon"), &mod_fast_weapon);
                                    ImGui::Checkbox(ENCRYPT("Weapon Size"), &mod_weapon_size);
                                    ImGui::Checkbox(ENCRYPT("Gun God X"), &mod_gun_god_x);
                                    ImGui::Checkbox(ENCRYPT("Gun God Y"), &mod_gun_god_y);
                                    ImGui::Checkbox(ENCRYPT("Gun God Z"), &mod_gun_god_z);
                                    ImGui::SliderFloat(ENCRYPT("Size Value"), &mod_weapon_size_val, 1.0f, 10.0f, "%.1f");
                                    ImGui::Checkbox(ENCRYPT("No Spread"), &mod_no_spread);
                                    ImGui::Checkbox(ENCRYPT("Fast Shoot"), &mod_fast_shoot);
                                    ImGui::Checkbox(ENCRYPT("Fast Switch"), &mod_fast_switch);
                                    ImGui::Checkbox(ENCRYPT("Fast Scope"), &mod_fast_scope);
                                    ImGui::Checkbox(ENCRYPT("No Shake"), &mod_no_shake);
                                    ImGui::Checkbox(ENCRYPT("Show Damage"), &mod_show_damage);
                                    ImGui::Checkbox(ENCRYPT("One Shoot"), &mod_one_shoot);
                                    ImGui::Checkbox(ENCRYPT("Bullets"), &mod_bullets);
                                    ImGui::Checkbox(ENCRYPT("Cross Hair"), &mod_crosshair);
                                    ImGui::Checkbox(ENCRYPT("Big Cross"), &mod_big_cross);
                                    ImGui::Checkbox(ENCRYPT("Rainbow"), &mod_rainbow_cross);
                                    ImGui::Checkbox(ENCRYPT("Spin"), &mod_spin_cross);
                                    ImGui::Checkbox(ENCRYPT("X-Hit"), &mod_xhit);
                                    ImGui::Checkbox(ENCRYPT("X-Hit V2"), &mod_xhit_v2);
                                    ImGui::Checkbox(ENCRYPT("X-Hit V3"), &mod_xhit_v3);
                                    ImGui::Checkbox(ENCRYPT("X-Hit V4"), &mod_xhit_v4);
                                    ImGui::Checkbox(ENCRYPT("Rainbow Hit"), &mod_rainbow_hit);
                                    ImGui::Checkbox(ENCRYPT("Rainbow V2"), &mod_rainbow_hit_v2);
                                    ImGui::SliderFloat(ENCRYPT("Hit Size"), &mod_hit_size, 1.0f, 10.0f, "%.1f");
                                } gui.end_group_box();

                                gui.group_box(ENCRYPT("2. Player"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::Checkbox(ENCRYPT("Boost Jump"), &mod_boost_jump);
                                    ImGui::SliderFloat(ENCRYPT("Jump Height"), &mod_jump_height, 100.0f, 3000.0f, "%.0f");
                                    ImGui::Checkbox(ENCRYPT("Bunny Jump"), &mod_bunny_jump);
                                    ImGui::Checkbox(ENCRYPT("Fly Player"), &mod_fly_player);
                                    ImGui::Checkbox(ENCRYPT("Auto Jump"), &mod_auto_jump);
                                    ImGui::Checkbox(ENCRYPT("Speed Knock"), &mod_speed_knock);
                                    ImGui::Checkbox(ENCRYPT("Boost Jump V2"), &mod_boost_jump_v2);
                                    ImGui::SliderFloat(ENCRYPT("Jump Value"), &mod_jump_val, 1.0f, 10.0f, "%.1f");
                                    ImGui::Checkbox(ENCRYPT("Bunny Jump V2"), &mod_bunny_jump_v2);
                                    ImGui::Checkbox(ENCRYPT("Bunny Jump V3"), &mod_bunny_jump_v3);
                                    ImGui::Checkbox(ENCRYPT("God View"), &mod_god_view);
                                    ImGui::Checkbox(ENCRYPT("No Gravity"), &mod_no_gravity);
                                    ImGui::Checkbox(ENCRYPT("Long Peek"), &mod_long_peek);
                                    ImGui::Checkbox(ENCRYPT("Crazy Player"), &mod_crazy_player);
                                    ImGui::Checkbox(ENCRYPT("Remove Fog"), &mod_remove_fog);
                                    ImGui::Checkbox(ENCRYPT("Dead"), &mod_dead_state);
                                    ImGui::Checkbox(ENCRYPT("Player Size"), &mod_player_size);
                                    ImGui::SliderFloat(ENCRYPT("Size Value##plr"), &mod_player_size_val, 1.0f, 10.0f, "%.1f");
                                    ImGui::Checkbox(ENCRYPT("Wide View"), &mod_wide_view);
                                    ImGui::SliderFloat(ENCRYPT("TPP Value"), &mod_tpp_val, 60.0f, 140.0f, "%.0f");
                                    ImGui::Checkbox(ENCRYPT("Fast Swim"), &mod_fast_swim);
                                    ImGui::Checkbox(ENCRYPT("Fast Swim V2"), &mod_fast_swim_v2);
                                } gui.end_group_box();
                                SameLine();
                                gui.group_box(ENCRYPT("3. Vehicle"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::Checkbox(ENCRYPT("Car Fly"), &mod_car_fly);
                                    ImGui::SliderFloat(ENCRYPT("Car X"), &mod_car_x, 1.0f, 10.0f, "%.1f");
                                    ImGui::SliderFloat(ENCRYPT("Car Y"), &mod_car_y, 1.0f, 10.0f, "%.1f");
                                    ImGui::SliderFloat(ENCRYPT("Car Z"), &mod_car_z, 1.0f, 10.0f, "%.1f");
                                    ImGui::Checkbox(ENCRYPT("Car Fast"), &mod_car_fast);
                                    ImGui::SliderFloat(ENCRYPT("Speed Value"), &mod_car_speed_val, 1.0f, 10.0f, "%.1f");
                                } gui.end_group_box();

                                gui.group_box(ENCRYPT("4. Parachute"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::Checkbox(ENCRYPT("Flash Parachute"), &mod_flash_parachute);
                                    ImGui::Checkbox(ENCRYPT("Flash V2"), &mod_flash_parachute_v2);
                                    ImGui::Checkbox(ENCRYPT("Flash V3"), &mod_flash_parachute_v3);
                                    ImGui::Checkbox(ENCRYPT("UP Parachute"), &mod_up_parachute);
                                    ImGui::Checkbox(ENCRYPT("Auto Parachute"), &mod_auto_parachute);
                                } gui.end_group_box();
                                SameLine();
                                gui.group_box(ENCRYPT("5. Teleport"), ImVec2(groupWidth, halfHeight)); {
                                    if (ImGui::Button(ENCRYPT("Teleport Near Player"), ImVec2(groupWidth - 24, 28))) {
                                        TriggerTeleportNearPlayer(g_LocalPlayer);
                                    }
                                    if (ImGui::Button(ENCRYPT("Teleport Near Vehicle"), ImVec2(groupWidth - 24, 28))) {
                                        TriggerTeleportNearVehicle(g_LocalPlayer);
                                    }
                                    if (ImGui::Button(ENCRYPT("Teleport Near Loot Box"), ImVec2(groupWidth - 24, 28))) {
                                        TriggerTeleportNearLootBox(g_LocalPlayer);
                                    }
                                } gui.end_group_box();

                                gui.group_box(ENCRYPT("6. VIP"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::Checkbox(ENCRYPT("Peek Fly"), &mod_peek_fly);
                                    ImGui::Checkbox(ENCRYPT("Tiger Jump"), &mod_tiger_jump);
                                    ImGui::SliderFloat(ENCRYPT("Gravity Value"), &mod_gravity_val, 1.0f, 10.0f, "%.1f");
                                    ImGui::Checkbox(ENCRYPT("Multi Jump"), &mod_multi_jump);
                                    ImGui::SliderFloat(ENCRYPT("Jump Value##vip"), &mod_vip_jump_val, 1.0f, 10.0f, "%.1f");
                                    ImGui::Checkbox(ENCRYPT("Jump Session 8"), &mod_jump_session_8);
                                    ImGui::SliderFloat(ENCRYPT("Velocity Value"), &mod_velocity_val, 1.0f, 10.0f, "%.1f");
                                    ImGui::SliderFloat(ENCRYPT("Air Value"), &mod_air_val, 1.0f, 10.0f, "%.1f");
                                    ImGui::SliderFloat(ENCRYPT("Fly Value"), &mod_fly_val, 1.0f, 10.0f, "%.1f");
                                    ImGui::SliderFloat(ENCRYPT("Energy Scale"), &mod_energy_scale, 1.0f, 10.0f, "%.1f");
                                    ImGui::SliderFloat(ENCRYPT("Gravity Scale"), &mod_gravity_scale, 1.0f, 10.0f, "%.1f");
                                    ImGui::SliderFloat(ENCRYPT("Game Speed"), &mod_game_speed, 1.0f, 10.0f, "%.1f");
                                    ImGui::Checkbox(ENCRYPT("God View (Fixed)"), &mod_god_view_fixed);
                                    ImGui::Checkbox(ENCRYPT("Magic Bullet"), &mod_magic_bullet);
                                    ImGui::SliderFloat(ENCRYPT("Magic X"), &mod_magic_x, 1.0f, 10.0f, "%.1f");
                                    ImGui::SliderFloat(ENCRYPT("Magic Y"), &mod_magic_y, 1.0f, 10.0f, "%.1f");
                                    ImGui::SliderFloat(ENCRYPT("Magic Z"), &mod_magic_z, 1.0f, 10.0f, "%.1f");
                                    ImGui::Checkbox(ENCRYPT("Change Crespo Shoot"), &mod_change_crespo_shoot);
                                } gui.end_group_box();
                                SameLine();
                                gui.group_box(ENCRYPT("7. Slow Motion"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::Checkbox(ENCRYPT("Slow Motion BAN"), &mod_slow_motion_ban);
                                    ImGui::SliderFloat(ENCRYPT("Gravity"), &mod_slow_gravity, 1.0f, 10.0f, "%.1f");
                                    ImGui::Checkbox(ENCRYPT("Slow Motion V2"), &mod_slow_motion_v2);
                                    ImGui::SliderFloat(ENCRYPT("Time"), &mod_slow_time, 1.0f, 10.0f, "%.1f");
                                } gui.end_group_box();
                                break;

                            case 4:
                                gui.group_box(ENCRYPT("Vehicles"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::Checkbox(ENCRYPT("vehicles"), &itemEsp.vehicles);
                                    ImGui::Checkbox(ENCRYPT("loot boxes"), &itemEsp.metro_chests);
                                    ImGui::SliderFloat(ENCRYPT("max distance"), &itemEsp.max_distance, 50, 300, "%.0f");
                                } gui.end_group_box();
                                SameLine();
                                gui.group_box(ENCRYPT("Loot"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::Checkbox(ENCRYPT("enable loot"), &lootEsp.enabled);
                                    ImGui::Checkbox(ENCRYPT("weapons"), &lootEsp.weapons);
                                    ImGui::Checkbox(ENCRYPT("attachments"), &lootEsp.attachments);
                                    ImGui::Checkbox(ENCRYPT("scopes"), &lootEsp.scopes);
                                } gui.end_group_box();
                                gui.group_box(ENCRYPT("Items"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::Checkbox(ENCRYPT("ammo"), &lootEsp.ammo);
                                    ImGui::Checkbox(ENCRYPT("meds"), &lootEsp.health);
                                    ImGui::Checkbox(ENCRYPT("backpacks"), &lootEsp.backpacks);
                                    ImGui::Checkbox(ENCRYPT("helmets"), &lootEsp.helmets);
                                    ImGui::Checkbox(ENCRYPT("vests"), &lootEsp.vests);
                                } gui.end_group_box();
                                SameLine();
                                gui.group_box(ENCRYPT("Metro"), ImVec2(groupWidth, halfHeight)); {
                                    ImGui::Checkbox(ENCRYPT("metro items"), &lootEsp.metro_items);
                                    ImGui::Checkbox(ENCRYPT("rare only"), &lootEsp.rare_only);
                                    ImGui::SliderFloat(ENCRYPT("loot distance"), &lootEsp.max_distance, 50, 200, "%.0f");
                                } gui.end_group_box();
                                break;

                            case 5:
                                gui.group_box(ENCRYPT("Main"), ImVec2(groupWidth, fullHeight)); {
                                    if (ImGui::Checkbox(ENCRYPT("watermark"), &g_WatermarkEnabled)) {
                                        SaveSettings();
                                    }
                                    if (ImGui::Checkbox(ENCRYPT("anti ban guard"), &g_AntiBanEnabled)) {
                                        SaveSettings();
                                    }
                                    bool hmMain = g_HandModeEnabled;
                                    if (ImGui::Checkbox(ENCRYPT("hand mode"), &hmMain)) {
                                        SetHandModeActive(hmMain);
                                        SaveSettings();
                                    }
                                    if (ImGui::Checkbox(ENCRYPT("hide record"), &g_HideRecordEnabled)) {
                                        ApplyHideRecordState();
                                        SaveSettings();
                                    }
                                } gui.end_group_box();
                                SameLine();
                                gui.group_box(ENCRYPT("Info"), ImVec2(groupWidth, fullHeight)); {
                                    ImGui::TextUnformatted(ENCRYPT("Open / Close: Tap Logo"));
                                    ImGui::TextUnformatted(ENCRYPT("Normal: 3-Finger x3 Tap"));
                                    ImGui::TextUnformatted(ENCRYPT("Hand Mode: 5-Finger x5 Tap"));
                                    ImGui::Text("Anti-Ban: %s", g_AntiBanEnabled ? "Active" : "Off");
                                    ImGui::Text("Status: %s", g_KeyTillText);
                                } gui.end_group_box();
                                break;

                            case 6:
                                gui.group_box(ENCRYPT("Scripts"), ImVec2(groupWidth, fullHeight)); {
                                    if (ImGui::Button(ENCRYPT("reset guest"), ImVec2(groupWidth - 30, 55))) {
                                        PerformGuestReset();
                                        ImGui::OpenPopup("Wait Message");
                                        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
                                            ImGui::CloseCurrentPopup();
                                        });
                                    }
                                    if (ImGui::BeginPopupModal("Wait Message", NULL, ImGuiWindowFlags_AlwaysAutoResize)) {
                                        ImGui::TextUnformatted("Guest account 5 seconds");
                                        ImGui::EndPopup();
                                    }
                                } gui.end_group_box();
                                SameLine();
                                gui.group_box(ENCRYPT("Config"), ImVec2(groupWidth, fullHeight)); {} gui.end_group_box();
                                break;
                        }
                    }

                    EndChild();
                    PopStyleVar(1);
                    ImGui::End();
                    PopStyleVar();
                }

                if (unlocked && g_SettingsWinOpen) {
                    float swW = 390.0f;
                    float swH = 290.0f;
                    ImGui::SetNextWindowPos(ImVec2((io.DisplaySize.x - swW) * 0.5f, (io.DisplaySize.y - swH) * 0.5f), ImGuiCond_FirstUseEver);
                    ImGui::SetNextWindowSize(ImVec2(swW, swH), ImGuiCond_Always);
                    PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(12, 12));
                    ImGui::Begin(ENCRYPT("##darkios_settings_modal"), &g_SettingsWinOpen, ImGuiWindowFlags_NoDecoration | ImGuiWindowFlags_NoBackground);
                    auto swWin = GetCurrentWindow();
                    auto swDraw = swWin->DrawList;
                    auto swPos = swWin->Pos;
                    auto swSize = swWin->Size;
                    g_SettingsWindowRect = CGRectMake(swPos.x, swPos.y, swSize.x, swSize.y);

                    swDraw->AddRectFilled(swPos, swPos + swSize, mainFill, 10.0f);
                    swDraw->AddRect(swPos, swPos + swSize, lineColor, 10.0f, 0, 1.0f);

                    SetCursorPos(ImVec2(swSize.x - 34.0f, 10.0f));
                    PushStyleColor(ImGuiCol_Button, ImVec4(0.13f, 0.13f, 0.16f, 0.90f));
                    PushStyleColor(ImGuiCol_ButtonHovered, ImVec4(0.24f, 0.24f, 0.28f, 1.00f));
                    PushStyleColor(ImGuiCol_ButtonActive, ImVec4(0.32f, 0.32f, 0.36f, 1.00f));
                    if (Button(ENCRYPT("X##close_settings"), ImVec2(24.0f, 22.0f))) {
                        g_SettingsWinOpen = false;
                    }
                    PopStyleColor(3);

                    SetCursorPos(ImVec2(12.0f, 12.0f));
                    gui.group_box(ENCRYPT("Settings"), ImVec2(swSize.x - 24.0f, swSize.y - 24.0f)); {
                        bool hmSet = g_HandModeEnabled;
                        if (ImGui::Checkbox(ENCRYPT("hand mode"), &hmSet)) {
                            SetHandModeActive(hmSet);
                            SaveSettings();
                        }
                        if (ImGui::Checkbox(ENCRYPT("watermark"), &g_WatermarkEnabled)) {
                            SaveSettings();
                        }
                        if (ImGui::Checkbox(ENCRYPT("anti ban guard"), &g_AntiBanEnabled)) {
                            SaveSettings();
                        }
                        ImGui::SliderFloat(ENCRYPT("menu width"), &g_MenuWidth, 420.0f, 960.0f, "%.0f");
                        ImGui::SliderFloat(ENCRYPT("menu height"), &g_MenuHeight, 300.0f, 680.0f, "%.0f");
                        if (ImGui::Button(ENCRYPT("reset size"), ImVec2(120.0f, 26.0f))) {
                            g_MenuWidth = 690.0f;
                            g_MenuHeight = 500.0f;
                            SaveSettings();
                        }
                    } gui.end_group_box();

                    ImGui::End();
                    PopStyleVar();
                }

                if (showWM) {
                    float wH = 108.0f;
                    float wW = 296.0f;
                    if (g_DarkIOSLogoTex && g_DarkIOSLogoSize.width > 0 && g_DarkIOSLogoSize.height > 0) {
                        float ratio = (float)(g_DarkIOSLogoSize.width / g_DarkIOSLogoSize.height);
                        wH = 108.0f;
                        wW = wH * ratio;
                    }
                    float maxAllowedW = std::max<float>(120.0f, io.DisplaySize.x - 24.0f);
                    if (wW > maxAllowedW) {
                        float scaleDown = maxAllowedW / wW;
                        wW *= scaleDown;
                        wH *= scaleDown;
                    }
                    float wx = std::clamp<float>((io.DisplaySize.x - wW) * 0.5f, 12.0f, std::max<float>(12.0f, io.DisplaySize.x - wW - 12.0f));
                    float wy = 24.0f;
                    if (wy + wH > io.DisplaySize.y - 12.0f) {
                        wy = std::max<float>(12.0f, io.DisplaySize.y - wH - 12.0f);
                    }
                    g_WatermarkHitRect = CGRectMake(wx, wy, wW, wH);

                    ImGui::SetNextWindowPos(ImVec2(wx, wy), ImGuiCond_Always);
                    ImGui::SetNextWindowSize(ImVec2(wW, wH), ImGuiCond_Always);
                    ImGui::PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(0, 0));
                    ImGui::PushStyleVar(ImGuiStyleVar_WindowBorderSize, 0.0f);
                    ImGui::Begin("##darkios_wm_logo", NULL, ImGuiWindowFlags_NoDecoration | ImGuiWindowFlags_NoBackground | ImGuiWindowFlags_NoMove | ImGuiWindowFlags_NoScrollbar | ImGuiWindowFlags_NoBringToFrontOnFocus);
                    ImVec2 p0 = ImGui::GetWindowPos();
                    if (g_DarkIOSLogoTex) {
                        ImGui::GetWindowDrawList()->AddImage(
                            (ImTextureID)(__bridge void*)g_DarkIOSLogoTex,
                            p0,
                            ImVec2(p0.x + wW, p0.y + wH),
                            ImVec2(0, 0),
                            ImVec2(1, 1),
                            IM_COL32(255, 255, 255, 255)
                        );
                    } else {
                        ImGui::GetWindowDrawList()->AddText(ImVec2(p0.x + 12.0f, p0.y + 42.0f), fgColor, ENCRYPT("DARK IOS"));
                    }
                    if (ImGui::InvisibleButton("##wm_logo_click", ImVec2(wW, wH))) {
                        menu_open = !menu_open;
                    }
                    ImGui::End();
                    ImGui::PopStyleVar(2);
                }

                ImGui::Render();
                ImDrawData* dd = ImGui::GetDrawData();
                if (dd && dd->Valid) {
                    ImGui_ImplMetal_RenderDrawData(dd, cb, re);
                }
                [re popDebugGroup];
                [re endEncoding];
                if (view.currentDrawable) {
                    [cb presentDrawable:view.currentDrawable];
                }
            }
            [cb commit];
        }
    } @catch (...) {}
}

- (void)mtkView:(MTKView*)view drawableSizeWillChange:(CGSize)size {}

@end
