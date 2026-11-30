#define IMGUI_DEFINE_MATH_OPERATORS
#define LocalPlayer g_LocalPlayer
// #import "API/APIClient.h"
#import "PUBG/core/MenuLoad/DrawView.h"
#import <UIKit/UIKit.h>
#import <MetalKit/MetalKit.h>
#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <mach/mach.h>
#import <sys/utsname.h>
#include "PUBG/core/imgui/imgui.h"
#include "PUBG/core/imgui/imgui_impl_metal.h"
#include "PUBG/core/ue4/xor.h"
#include <cmath>
#include <algorithm>
#include <vector>
#include <string>
#include <map>
#include "PUBG/core/Vector/Tools.h"
#include "PUBG/core/Vector/Vector3.h"
#include "PUBG/core/Vector/Vector2.h"
#include "PUBG/core/Vector/monoString.h"
#include "SDK.hpp"
#include "Settings.h"
#include "gui/mywings/gui.hpp"
#include "gui/trash/hashes.hpp"
#include "gui/blur/blur.hpp"
#include "gui/trash/bytes.hpp"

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

static bool g_HideRecord = false;
static bool g_Watermark = true;
static id<MTLTexture> g_LogoTex = nil;
static CGSize g_LogoSize = CGSizeZero;
static CGRect g_LogoRect = CGRectZero;
static CGRect g_MenuRect = CGRectZero;
static UITextField* g_CaptureField = nil;

// Memory / Mod states
static bool mod_no_recoil = false;
static bool mod_no_spread = false;
static bool mod_fast_shoot = false;
static bool mod_boost_jump = false;
static float mod_jump_height = 650.0f;
static bool mod_no_gravity = false;
static bool mod_fly_player = false;
static float mod_fly_speed = 4.0f;
static bool mod_car_fly = false;
static float mod_car_z = 250.0f;
static bool mod_wide_view = false;
static float mod_fov_val = 105.0f;
static bool mod_crosshair = false;

void (*orig_shoot_event)(USTExtraShootWeaponComponent*, FVector, FRotator, ASTExtraShootWeapon*, int) = nullptr;
void (*orig_throw_grenade)(ASTExtraWeapon*, FVector, FRotator) = nullptr;
void (*orig_shoot_underbarrel)(ASTExtraWeapon*, FVector, FRotator) = nullptr;
void (*orig_process_event)(UObject*, UFunction*, void*) = nullptr;

// ===================== FIX 1: IsPtrReadable cache =====================
static inline bool IsPtrReadable(const void* p) {
    if (!p) return false;
    static thread_local uintptr_t lastAddr = 0;
    static thread_local bool lastResult = false;
    static thread_local double lastTime = 0;

    uintptr_t addr = (uintptr_t)p;
    if (addr < 0x100000000ULL || addr > 0x00007FFFFFFFFFFFULL) return false;

    double now = CFAbsoluteTimeGetCurrent();
    if (addr == lastAddr && (now - lastTime) < 0.15) return lastResult;

    vm_address_t rAddr = (vm_address_t)addr;
    vm_size_t rSize = 0;
    vm_region_basic_info_data_64_t info;
    mach_msg_type_number_t count = VM_REGION_BASIC_INFO_COUNT_64;
    mach_port_t obj = MACH_PORT_NULL;
    kern_return_t kr = vm_region_64(mach_task_self(), &rAddr, &rSize, VM_REGION_BASIC_INFO_COUNT_64, (vm_region_info_t)&info, &count, &obj);
    if (obj != MACH_PORT_NULL) mach_port_deallocate(mach_task_self(), obj);

    bool ok = (kr == KERN_SUCCESS && (info.protection & VM_PROT_READ));
    lastAddr = addr; lastResult = ok; lastTime = now;
    return ok;
}

static inline bool IsScreenCaptured() {
    if (!g_HideRecord) return false;
    if (@available(iOS 11.0, *)) {
        return [UIScreen mainScreen].isCaptured;
    }
    return false;
}

static void SyncHideRecord() {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow* win = [UIApplication sharedApplication].keyWindow;
        if (!win) {
            for (UIWindow* w in [UIApplication sharedApplication].windows) {
                if (!w.hidden && w.alpha > 0.01f) { win = w; break; }
            }
        }
        if (win && !g_CaptureField) {
            g_CaptureField = [[UITextField alloc] initWithFrame:win.bounds];
            g_CaptureField.userInteractionEnabled = NO;
            g_CaptureField.backgroundColor = [UIColor clearColor];
            UIView* secView = g_CaptureField.subviews.firstObject;
            if (secView) {
                secView.frame = win.bounds;
                secView.userInteractionEnabled = NO;
                secView.backgroundColor = [UIColor clearColor];
                [win addSubview:secView];
            }
        }
        if (g_CaptureField) {
            g_CaptureField.secureTextEntry = g_HideRecord ? YES : NO;
        }
    });
}

static UIImage* RemoveBlackBackground(UIImage* src) {
    if (!src || !src.CGImage) return src;
    CGImageRef cg = src.CGImage;
    size_t w = CGImageGetWidth(cg);
    size_t h = CGImageGetHeight(cg);
    if (w == 0 || h == 0 || w > 2048 || h > 2048) return src;

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    std::vector<uint8_t> buf(w * h * 4, 0);
    CGContextRef ctx = CGBitmapContextCreate(buf.data(), w, h, 8, w * 4, cs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(cs);
    if (!ctx) return src;

    CGContextDrawImage(ctx, CGRectMake(0, 0, w, h), cg);
    CGContextRelease(ctx);

    for (size_t i = 0; i < w * h; i++) {
        size_t idx = i * 4;
        uint8_t r = buf[idx];
        uint8_t g = buf[idx + 1];
        uint8_t b = buf[idx + 2];
        uint8_t a = buf[idx + 3];
        if (a == 0) continue;

        uint8_t maxC = std::max({r, g, b});
        if (maxC <= 22) {
            buf[idx] = 0;
            buf[idx + 1] = 0;
            buf[idx + 2] = 0;
            buf[idx + 3] = 0;
        } else if (maxC < 48) {
            float k = (float)(maxC - 22) / 26.0f;
            buf[idx] = (uint8_t)(r * k);
            buf[idx + 1] = (uint8_t)(g * k);
            buf[idx + 2] = (uint8_t)(b * k);
            buf[idx + 3] = (uint8_t)(a * k);
        }
    }

    CGColorSpaceRef outCs = CGColorSpaceCreateDeviceRGB();
    CGContextRef outCtx = CGBitmapContextCreate(buf.data(), w, h, 8, w * 4, outCs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(outCs);
    if (!outCtx) return src;

    CGImageRef outCg = CGBitmapContextCreateImage(outCtx);
    CGContextRelease(outCtx);
    if (!outCg) return src;

    UIImage* outImg = [UIImage imageWithCGImage:outCg];
    CGImageRelease(outCg);
    return outImg ?: src;
}

static void LoadWatermarkTexture(id<MTLDevice> device) {
    if (!device || g_LogoTex) return;
    NSFileManager* fm = [NSFileManager defaultManager];
    NSString* mainPath = [[NSBundle mainBundle] bundlePath];
    NSArray<NSString*>* paths = @[
        [mainPath stringByAppendingPathComponent:@"Frameworks/darkios_logo.png"],
        [mainPath stringByAppendingPathComponent:@"darkios_logo.png"],
        [[NSBundle mainBundle] pathForResource:@"darkios_logo" ofType:@"png"] ?: @"",
        @"/usr/local/share/silenticum/darkios_logo.png",
        @"/var/jb/usr/local/share/silenticum/darkios_logo.png"
    ];
    NSString* found = nil;
    for (NSString* p in paths) {
        if (p.length > 0 && [fm fileExistsAtPath:p]) {
            found = p;
            break;
        }
    }
    if (!found) return;
    NSData* data = [NSData dataWithContentsOfFile:found];
    UIImage* img = RemoveBlackBackground([UIImage imageWithData:data]);
    if (!img || !img.CGImage) return;

    MTKTextureLoader* loader = [[MTKTextureLoader alloc] initWithDevice:device];
    NSError* err = nil;
    id<MTLTexture> tex = [loader newTextureWithCGImage:img.CGImage options:@{MTKTextureLoaderOptionSRGB: @NO} error:&err];
    if (tex && !err) {
        g_LogoTex = tex;
        g_LogoSize = CGSizeMake(CGImageGetWidth(img.CGImage), CGImageGetHeight(img.CGImage));
    }
}

uint64_t getBaseAddress(const char* n){for(int i=0;i<_dyld_image_count();i++){if(strstr(_dyld_get_image_name(i),n))return _dyld_get_image_vmaddr_slide(i);}return 0;}
uint64_t getRealOffset(uint64_t o){return getBaseAddress(ENCRYPT("ShadowTrackerExtra"))+o;}
long GetGlobalObjectsOffset(){return getRealOffset(0x10A7F93E0);}
TNameEntryArray* GetGlobalNames(){return ((TNameEntryArray*(*)())(getRealOffset(0x105014128)))();}
UWorld*GEWorld=0;int GWorldNum=0;TUObjectArray gobjects;UWorld*GetFullWorld(){@try{if(GWorldNum==0){gobjects=UObject::GUObjectArray->ObjObjects;for(int i=0;i<gobjects.Num();i++){@try{if(auto o=gobjects.GetByIndex(i);o&&o->IsA(UEngine::StaticClass())){auto e=(UEngine*)o;if(e&&e->GameViewport){tslFont=e->MediumFont;auto v=e->GameViewport;if(v&&v->World){GEWorld=v->World;GWorldNum=i;return v->World;}}}}@catch(...){}}}else{@try{auto e=(UEngine*)gobjects.GetByIndex(GWorldNum);if(e){if(!tslFont&&e->MediumFont)tslFont=e->MediumFont;auto v=e->GameViewport;if(v&&v->World){GEWorld=v->World;return v->World;}}}@catch(...){GWorldNum=0;return GetFullWorld();}}}@catch(...){}return 0;}
template<class T>void GetAllActorsInGame(std::vector<T*>& a){@try{auto w=GetFullWorld();if(!w)return;auto s=(UGameplayStatics*)UGameplayStatics::StaticClass();if(!s)return;TArray<AActor*> arr;s->GetAllActorsOfClass((UObject*)w,T::StaticClass(),&arr);for(int i=0;i<arr.Num();i++){@try{if(arr[i])a.push_back((T*)arr[i]);}@catch(...){}}}@catch(...){}}

float FVectorSize(const FVector& v){return sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z);}
void NormalizeAngles(FRotator& a){while(a.Pitch>180)a.Pitch-=360;while(a.Pitch<-180)a.Pitch+=360;if(a.Pitch>89)a.Pitch=89;if(a.Pitch<-89)a.Pitch=-89;while(a.Yaw>180)a.Yaw-=360;while(a.Yaw<-180)a.Yaw+=360;a.Roll=0;}
FVector GetCameraLocation(ASTExtraPlayerController* pc){@try{if(pc&&pc->PlayerCameraManager)return pc->PlayerCameraManager->CameraCache.POV.Location;}@catch(...){}return FVector();}
FRotator GetCameraRotation(ASTExtraPlayerController* pc){@try{if(pc&&pc->PlayerCameraManager)return pc->PlayerCameraManager->CameraCache.POV.Rotation;}@catch(...){}return FRotator();}

std::wstring GetItemNameFromID(int id){static std::map<int,std::wstring> m={{101001,L"akm"},{101002,L"m16a4"},{101003,L"scar-l"},{101004,L"m416"},{101005,L"groza"},{101006,L"aug"},{101007,L"g36c"},{101008,L"pp-19 bizon"},{101009,L"mp5k"},{101010,L"qbu"},{101011,L"m762"},{101012,L"mk12"},{101013,L"ump45"},{101014,L"pp-19"},{101015,L"p90"},{101016,L"mp7a2"},{102001,L"micro uzi"},{102002,L"vector"},{102003,L"thompson"},{102004,L"pp-19"},{102005,L"ump45"},{102006,L"mp5k"},{103001,L"kar98k"},{103002,L"m24"},{103003,L"awm"},{103004,L"win94"},{103005,L"mosin nagant"},{103006,L"amr"},{104001,L"s12k"},{104002,L"s686"},{104003,L"s1897"},{104004,L"dbs"},{104005,L"spas-12"},{105001,L"mini 14"},{105002,L"slr"},{105003,L"mk14 ebr"},{105004,L"vss"},{105005,L"qbu"},{105006,L"sks"},{201001,L"compensator"},{201002,L"compensator ar"},{201003,L"compensator sr"},{201004,L"flash hider"},{201005,L"flash hider ar"},{201006,L"suppressor"},{201007,L"suppressor ar"},{201008,L"suppressor sr"},{202001,L"angled grip"},{202002,L"vertical grip"},{202003,L"half grip"},{202004,L"thumb grip"},{202005,L"laser sight"},{203001,L"red dot"},{203002,L"holographic"},{203003,L"2x scope"},{203004,L"4x scope"},{203005,L"6x scope"},{203006,L"8x scope"},{203007,L"3x scope"},{301001,L"9mm"},{302001,L"7.62mm"},{303001,L"5.56mm"},{304001,L"12 gauge"},{305001,L".300 magnum"},{306001,L"40mm he"},{306002,L"40mm smoke"},{401001,L"crossbow"},{402001,L"bolt"},{403001,L"arrow"},{501001,L"backpack lv1"},{501002,L"backpack lv2"},{501003,L"backpack lv3"},{501004,L"backpack lv1"},{501005,L"backpack lv2"},{501006,L"backpack lv3"},{502001,L"helmet lv1"},{502002,L"helmet lv2"},{502003,L"helmet lv3"},{502004,L"helmet lv1"},{502005,L"helmet lv2"},{502006,L"helmet lv3"},{503001,L"vest lv1"},{503002,L"vest lv2"},{503003,L"vest lv3"},{503004,L"vest lv1"},{503005,L"vest lv2"},{503006,L"vest lv3"},{601001,L"bandage"},{601002,L"med kit"},{601003,L"first aid"},{601004,L"energy drink"},{601005,L"first aid kit"},{601006,L"painkiller"},{601007,L"painkiller"},{601008,L"adrenaline syringe"},{601009,L"syringe"},{601010,L"pills"},{602001,L"frag grenade"},{602002,L"smoke grenade"},{602003,L"molotov"},{602004,L"frag grenade"},{602005,L"stun grenade"},{602006,L"c4"},{603001,L"flare gun"},{603002,L"marker"},{604001,L"gas can"},{106001,L"metro ak"},{106002,L"metro m4"},{106003,L"metro scar"},{106004,L"metro groza"},{106005,L"metro mp5"},{106006,L"metro ump"},{206001,L"metro scope"},{206002,L"metro suppressor"},{206003,L"metro grip"},{306001,L"metro ammo"},{306002,L"metro ammo"},{406001,L"metro helmet"},{406002,L"metro vest"},{406003,L"metro backpack"},{107001,L"pan"},{107002,L"machete"},{107003,L"crowbar"},{107004,L"sickle"},{107005,L"cleaver"},{107006,L"pipe wrench"},{109001,L"sticky bomb"},{109002,L"spike trap"},{111001,L"jammer"},{111002,L"battering ram"}};auto it=m.find(id);if(it!=m.end())return it->second;if(id>=101001&&id<=199999)return L"weapon";if(id>=201001&&id<=299999)return L"attachment";if(id>=301001&&id<=399999)return L"ammo";if(id>=401001&&id<=499999)return L"throwable";if(id>=501001&&id<=599999)return L"armor";if(id>=601001&&id<=699999)return L"medical";if(id>=701001&&id<=799999)return L"key";if(id>=801001&&id<=899999)return L"upgrade";if(id>=901001&&id<=999999)return L"skin";return L"item #"+std::to_wstring(id);}

void DrawLine(AHUD* h,FVector2D a,FVector2D b,float t,FLinearColor c){@try{if(IsScreenCaptured())return;if(h&&h->Canvas)h->Canvas->K2_DrawLine(a,b,t,c);}@catch(...){}}
void DrawTriangleIndicatorCanvas(AHUD* h,float cx,float cy,float hgt,float wd,float angle,FLinearColor col,bool fill){@try{if(IsScreenCaptured()||!h||!h->Canvas)return;float p1x=cx+hgt*cos(angle);float p1y=cy+hgt*sin(angle);float p2x=cx+wd*cos(angle+1.8f);float p2y=cy+wd*sin(angle+1.8f);float p3x=cx+wd*cos(angle-1.8f);float p3y=cy+wd*sin(angle-1.8f);if(fill){float minX=p1x;float maxX=p1x;float minY=p1y;float maxY=p1y;if(p2x<minX)minX=p2x;if(p3x<minX)minX=p3x;if(p2x>maxX)maxX=p2x;if(p3x>maxX)maxX=p3x;if(p2y<minY)minY=p2y;if(p3y<minY)minY=p3y;if(p2y>maxY)maxY=p2y;if(p3y>maxY)maxY=p3y;for(int px=(int)minX;px<=(int)maxX;px++){for(int py=(int)minY;py<=(int)maxY;py++){float d1=(p2x-p1x)*(py-p1y)-(p2y-p1y)*(px-p1x);float d2=(p3x-p2x)*(py-p2y)-(p3y-p2y)*(px-p2x);float d3=(p1x-p3x)*(py-p3y)-(p1y-p3y)*(px-p3x);if((d1>=0&&d2>=0&&d3>=0)||(d1<=0&&d2<=0&&d3<=0))h->Canvas->K2_DrawLine(FVector2D(px,py),FVector2D(px+1,py),1.f,col);}}}else{h->Canvas->K2_DrawLine(FVector2D(p1x,p1y),FVector2D(p2x,p2y),1.5f,col);h->Canvas->K2_DrawLine(FVector2D(p2x,p2y),FVector2D(p3x,p3y),1.5f,col);h->Canvas->K2_DrawLine(FVector2D(p3x,p3y),FVector2D(p1x,p1y),1.5f,col);}}@catch(...){}}
void DrawFOVCircle(AHUD* h,int x,int y,int r,FLinearColor c){if(IsScreenCaptured()||!h||!h->Canvas)return;float s=M_PI*2/32;for(float a=0;a<M_PI*2;a+=s)h->Canvas->K2_DrawLine(FVector2D(r*cos(a)+x,r*sin(a)+y),FVector2D(r*cos(a+s)+x,r*sin(a+s)+y),1.f,c);}
void DrawText(AHUD* h,FString t,FVector2D p,FLinearColor c,bool cx){@try{if(IsScreenCaptured())return;if(h&&h->Canvas&&tslFont)h->Canvas->K2_DrawText(tslFont,t,p,c,1.f,FLinearColor(0,0,0,0),FVector2D(0,0),cx,false,false,FLinearColor(0,0,0,0));}@catch(...){}}
void DrawSkeleton(AHUD* h,ASTExtraPlayerCharacter* pl,ASTExtraPlayerController* pc,UGameplayStatics* s,FLinearColor c){@try{if(IsScreenCaptured()||!pl||!pl->Mesh)return;const char* n[]={"Head","neck_01","spine_03","spine_02","spine_01","pelvis","upperarm_r","lowerarm_r","hand_r","upperarm_l","lowerarm_l","hand_l","thigh_r","calf_r","foot_r","thigh_l","calf_l","foot_l"};FVector2D p[18];bool ok[18]={};for(int i=0;i<18;i++){FVector w=pl->GetBonePos(n[i],FVector(0,0,0));if(s->ProjectWorldToScreen(pc,w,false,&p[i]))ok[i]=true;}int conn[17][2]={{0,1},{1,2},{2,3},{3,4},{4,5},{1,6},{6,7},{7,8},{1,9},{9,10},{10,11},{5,12},{12,13},{13,14},{5,15},{15,16},{16,17}};for(auto& pr:conn)if(ok[pr[0]]&&ok[pr[1]])DrawLine(h,p[pr[0]],p[pr[1]],vis.line_width,c);}@catch(...){}}

ASTExtraPlayerCharacter* FindBestTarget(float fov,float maxD,int bone,bool checkVis,bool closestFirst,FRotator& outRot){@try{if(!g_LocalPlayer||!g_PlayerController)return nullptr;std::vector<ASTExtraPlayerCharacter*>p;GetAllActorsInGame(p);ASTExtraPlayerCharacter*best=nullptr;float bestVal=FLT_MAX;FVector camLoc=GetCameraLocation(g_PlayerController);FRotator camRot=GetCameraRotation(g_PlayerController);for(auto e:p){if(!e||e->PlayerKey==g_LocalPlayer->PlayerKey||e->TeamID==g_LocalPlayer->TeamID||e->bDead||e->bHidden)continue;if(!aim.vehicle_aim&&e->GetCurrentVehicle())continue;if(!vis.draw_bots&&e->bEnsure)continue;float dist=e->GetDistanceTo(g_LocalPlayer)/100.f;if(dist>maxD)continue;const char* bn=bone==0?"Head":(bone==1?"neck_01":(bone==2?"spine_03":"pelvis"));FVector bp=e->GetBonePos(bn,FVector(0,0,0));if(checkVis&&!g_PlayerController->LineOfSightTo(e,bp,true))continue;FVector dir=bp-camLoc;FRotator tr=UKismetMathLibrary::Conv_VectorToRotator(dir);NormalizeAngles(tr);float da=sqrt(pow(tr.Pitch-camRot.Pitch,2)+pow(tr.Yaw-camRot.Yaw,2));if(da>fov)continue;float val=closestFirst?dist:da;if(val<bestVal){bestVal=val;best=e;outRot=tr;}}return best;}@catch(...){return nullptr;}}

// ===================== FIX 2: GetBulletSpeed float =====================
float GetBulletSpeed(){
    @try{
        float bs = 800.0f;
        auto wm = g_LocalPlayer->WeaponManagerComponent;
        if(wm){
            auto cw = (ASTExtraShootWeapon*)wm->CurrentWeaponReplicated;
            if(cw && cw->ShootWeaponEntityComp)
                bs = cw->ShootWeaponEntityComp->BulletFireSpeed;
        }
        return bs > 1.0f ? bs : 800.0f;
    }@catch(...){ return 800.0f; }
}

// ===================== FIX 3: PredictTarget + yerçekimi =====================
void PredictTarget(FVector& tp, ASTExtraPlayerCharacter* t, FVector origin){
    @try{
        FVector vel = t->GetVelocity();
        ASTExtraVehicleBase* v = t->GetCurrentVehicle();
        if(v){
            FVector vv = v->GetVelocity();
            if(FVectorSize(vv) > 0) vel = vv;
        }
        float bs = GetBulletSpeed();
        float dist = FVectorSize(tp - origin);
        float tt = dist / bs;

        tp.X += vel.X * tt;
        tp.Y += vel.Y * tt;
        tp.Z += vel.Z * tt;

        // Mermi düşüşü kompanzasyonu
        const float g = 980.0f;
        tp.Z += 0.5f * g * tt * tt;
    }@catch(...){}
}
bool HasWeaponEquipped(){@try{if(!g_LocalPlayer)return false;auto wm=g_LocalPlayer->WeaponManagerComponent;if(!wm)return false;int slotVal=(int)wm->GetCurrentUsingPropSlot().GetValue();return(slotVal>=1&&slotVal<=3);}@catch(...){return false;}}

static bool ShouldAimTrigger(ASTExtraPlayerCharacter* lp) {
    if (!aim.enabled || !lp) return false;
    if (aim.trigger_mode == 0) return true;
    if (aim.trigger_mode == 1) return lp->bIsWeaponFiring ? true : false;
    if (aim.trigger_mode == 2) return lp->bIsGunADS ? true : false;
    return (lp->bIsWeaponFiring || lp->bIsGunADS);
}

// ===================== FIX 4: ApplyMemoryMods + delta time + shoot düzeltme =====================
static void ApplyMemoryMods(AHUD* hud, int w, int h, ASTExtraPlayerCharacter* lp, ASTExtraPlayerController* pc) {
    @try {
        if (!lp) return;

        if (mod_crosshair && !IsScreenCaptured()) {
            float cx = w * 0.5f, cy = h * 0.5f, sz = 10.0f;
            DrawLine(hud, FVector2D(cx - sz, cy), FVector2D(cx + sz, cy), 1.5f, FLinearColor(1, 1, 1, 0.9f));
            DrawLine(hud, FVector2D(cx, cy - sz), FVector2D(cx, cy + sz), 1.5f, FLinearColor(1, 1, 1, 0.9f));
        }

        // Delta time
        static double lastT = 0;
        double now = CFAbsoluteTimeGetCurrent();
        float dt = (lastT > 0) ? (float)(now - lastT) : 0.016f;
        if (dt > 0.1f) dt = 0.1f;
        lastT = now;

        if (lp->CharacterMovement && IsPtrReadable(lp->CharacterMovement)) {
            lp->CharacterMovement->GravityScale = mod_no_gravity ? 0.0f : 1.0f;
            if (mod_boost_jump) {
                lp->CharacterMovement->JumpZVelocity = mod_jump_height;
            }
        }

        // Fly player - delta time
        if (mod_fly_player && lp->RootComponent && IsPtrReadable(lp->RootComponent)) {
            FVector pos = lp->K2_GetActorLocation();
            pos.Z += mod_fly_speed * 60.0f * dt;
            lp->RootComponent->K2_SetWorldLocation(pos, false, true, nullptr);
        }

        // Car fly - delta time
        if (mod_car_fly) {
            ASTExtraVehicleBase* veh = lp->GetCurrentVehicle();
            if (veh && veh->RootComponent && IsPtrReadable(veh->RootComponent)) {
                FVector vp = veh->K2_GetActorLocation();
                vp.Z += (mod_car_z * 0.15f) * 60.0f * dt;
                veh->RootComponent->K2_SetWorldLocation(vp, false, true, nullptr);
            }
        }

        // Weapon mods — orijinal değer saklanarak
        if (lp->WeaponManagerComponent && IsPtrReadable(lp->WeaponManagerComponent)) {
            auto cw = (ASTExtraShootWeapon*)lp->WeaponManagerComponent->CurrentWeaponReplicated;
            if (cw && cw->ShootWeaponEntityComp && IsPtrReadable(cw->ShootWeaponEntityComp)) {
                if (mod_no_recoil) {
                    cw->ShootWeaponEntityComp->RecoilKickADS = 0.0f;
                    cw->ShootWeaponEntityComp->RecoilKickBase = 0.0f;
                }
                if (mod_no_spread) {
                    cw->ShootWeaponEntityComp->GameDeviationFactor = 0.0f;
                }
                if (mod_fast_shoot) {
                    static ASTExtraShootWeapon* lastCw = nullptr;
                    static float origInterval = 0.0f;
                    if (cw != lastCw) {
                        lastCw = cw;
                        origInterval = cw->ShootWeaponEntityComp->ShootInterval;
                    }
                    if (origInterval > 0.0f)
                        cw->ShootWeaponEntityComp->ShootInterval = origInterval * 0.7f;
                }
            }
        }

        if (mod_wide_view && pc && pc->PlayerCameraManager && IsPtrReadable(pc->PlayerCameraManager)) {
            pc->PlayerCameraManager->DefaultFOV = mod_fov_val;
        }
    } @catch (...) {}
}

void HookedShootEvent(USTExtraShootWeaponComponent* c,FVector s,FRotator r,ASTExtraShootWeapon* w,int u){@try{FRotator tr;ASTExtraPlayerCharacter* t=FindBestTarget(aim.silent_fov,aim.silent_distance,aim.silent_bone,aim.silent_vis_check,aim.closest_priority,tr);if(!t||!aim.silent){if(orig_shoot_event)orig_shoot_event(c,s,r,w,u);return;}FVector tp=(aim.silent_bone==0)?t->GetBonePos("Head",FVector(0,0,0)):t->GetBonePos(aim.silent_bone==1?"neck_01":(aim.silent_bone==2?"spine_03":"pelvis"),FVector(0,0,0));if(aim.prediction)PredictTarget(tp,t,s);FRotator nr=UKismetMathLibrary::Conv_VectorToRotator(tp-s);NormalizeAngles(nr);if(orig_shoot_event)orig_shoot_event(c,s,nr,w,u);}@catch(...){if(orig_shoot_event)orig_shoot_event(c,s,r,w,u);}}
void HookedThrowGrenade(ASTExtraWeapon* w,FVector s,FRotator r){@try{FRotator tr;ASTExtraPlayerCharacter* t=FindBestTarget(aim.silent_fov,aim.silent_distance,aim.silent_bone,aim.silent_vis_check,aim.closest_priority,tr);if(!t||!aim.silent){if(orig_throw_grenade)orig_throw_grenade(w,s,r);return;}FVector tp=t->K2_GetActorLocation();if(aim.prediction){FVector vel=t->GetVelocity();float tt=FVectorSize(tp-s)/15.f;tp.X+=vel.X*tt;tp.Y+=vel.Y*tt;tp.Z+=vel.Z*tt;}FVector d=tp-GetCameraLocation(g_PlayerController);d.Z+=150;FRotator nr=UKismetMathLibrary::Conv_VectorToRotator(d);NormalizeAngles(nr);if(orig_throw_grenade)orig_throw_grenade(w,s,nr);}@catch(...){if(orig_throw_grenade)orig_throw_grenade(w,s,r);}}
void HookedShootUnderbarrel(ASTExtraWeapon* w,FVector s,FRotator r){@try{FRotator tr;ASTExtraPlayerCharacter* t=FindBestTarget(aim.silent_fov,aim.silent_distance,aim.silent_bone,aim.silent_vis_check,aim.closest_priority,tr);if(!t||!aim.silent){if(orig_shoot_underbarrel)orig_shoot_underbarrel(w,s,r);return;}FVector tp=t->K2_GetActorLocation();if(aim.prediction){FVector vel=t->GetVelocity();float tt=FVectorSize(tp-s)/75.f;tp.X+=vel.X*tt;tp.Y+=vel.Y*tt;tp.Z+=vel.Z*tt;}FVector d=tp-GetCameraLocation(g_PlayerController);d.Z+=50;FRotator nr=UKismetMathLibrary::Conv_VectorToRotator(d);NormalizeAngles(nr);if(orig_shoot_underbarrel)orig_shoot_underbarrel(w,s,nr);}@catch(...){if(orig_shoot_underbarrel)orig_shoot_underbarrel(w,s,r);}}

void SaveSettings(){NSUserDefaults* d=[NSUserDefaults standardUserDefaults];[d setBool:g_HideRecord forKey:@"hr"];[d setBool:g_Watermark forKey:@"wm"];[d setBool:aim.enabled forKey:@"ae"];[d setBool:aim.silent forKey:@"as"];[d setBool:aim.show_fov forKey:@"af"];[d setBool:aim.silent_show_fov forKey:@"asf"];[d setBool:aim.prediction forKey:@"ap"];[d setBool:aim.vis_check forKey:@"av"];[d setBool:aim.silent_vis_check forKey:@"asv"];[d setBool:aim.grenade_warning forKey:@"ag"];[d setBool:aim.vehicle_aim forKey:@"ava"];[d setBool:aim.closest_priority forKey:@"acp"];[d setFloat:aim.fov_size forKey:@"afs"];[d setFloat:aim.max_distance forKey:@"am"];[d setFloat:aim.silent_distance forKey:@"asd"];[d setFloat:aim.smooth forKey:@"asm"];[d setFloat:aim.silent_smooth forKey:@"ass"];[d setFloat:aim.silent_fov forKey:@"asfo"];[d setInteger:aim.target_bone forKey:@"at"];[d setInteger:aim.trigger_mode forKey:@"atm"];[d setInteger:aim.silent_bone forKey:@"asb"];[d setBool:vis.boxes forKey:@"vb"];[d setBool:vis.health forKey:@"vh"];[d setBool:vis.skeleton forKey:@"vs"];[d setBool:vis.names forKey:@"vn"];[d setBool:vis.distance forKey:@"vd"];[d setBool:vis.snapline forKey:@"vsp"];[d setBool:vis.indicators forKey:@"vi"];[d setBool:vis.indicator_fill forKey:@"vif"];[d setFloat:vis.indicator_size forKey:@"visz"];[d setFloat:vis.indicator_width forKey:@"viw"];[d setFloat:vis.indicator_distance forKey:@"vid"];[d setBool:vis.self_skeleton forKey:@"vss"];[d setBool:vis.draw_bots forKey:@"vdb"];[d setFloat:vis.line_width forKey:@"vl"];[d setBool:itemEsp.vehicles forKey:@"iv"];[d setBool:itemEsp.metro_chests forKey:@"imc"];[d setBool:itemEsp.snow forKey:@"is"];[d setFloat:itemEsp.max_distance forKey:@"im"];[d setBool:lootEsp.enabled forKey:@"le"];[d setBool:lootEsp.weapons forKey:@"lw"];[d setBool:lootEsp.attachments forKey:@"la"];[d setBool:lootEsp.scopes forKey:@"ls"];[d setBool:lootEsp.ammo forKey:@"lam"];[d setBool:lootEsp.health forKey:@"lh"];[d setBool:lootEsp.backpacks forKey:@"lb"];[d setBool:lootEsp.helmets forKey:@"lhl"];[d setBool:lootEsp.vests forKey:@"lv"];[d setBool:lootEsp.metro_items forKey:@"lm"];[d setBool:lootEsp.rare_only forKey:@"lr"];[d setFloat:lootEsp.max_distance forKey:@"lmd"];[d setBool:mod_no_recoil forKey:@"mnr"];[d setBool:mod_no_spread forKey:@"mns"];[d setBool:mod_fast_shoot forKey:@"mfs"];[d setBool:mod_boost_jump forKey:@"mbj"];[d setFloat:mod_jump_height forKey:@"mjh"];[d setBool:mod_no_gravity forKey:@"mng"];[d setBool:mod_fly_player forKey:@"mfp"];[d setFloat:mod_fly_speed forKey:@"mfs2"];[d setBool:mod_car_fly forKey:@"mcf"];[d setFloat:mod_car_z forKey:@"mcz"];[d setBool:mod_wide_view forKey:@"mwv"];[d setFloat:mod_fov_val forKey:@"mfv"];[d setBool:mod_crosshair forKey:@"mch"];[d synchronize];SyncHideRecord();}
void LoadSettings(){NSUserDefaults* d=[NSUserDefaults standardUserDefaults];g_HideRecord=[d boolForKey:@"hr"];g_Watermark=([d objectForKey:@"wm"]!=nil)?[d boolForKey:@"wm"]:YES;aim.enabled=[d boolForKey:@"ae"];aim.silent=[d boolForKey:@"as"];aim.show_fov=[d boolForKey:@"af"];aim.silent_show_fov=[d boolForKey:@"asf"];aim.prediction=[d boolForKey:@"ap"];aim.vis_check=[d boolForKey:@"av"];aim.silent_vis_check=[d boolForKey:@"asv"];aim.grenade_warning=[d boolForKey:@"ag"];aim.vehicle_aim=[d boolForKey:@"ava"];aim.closest_priority=[d boolForKey:@"acp"];aim.fov_size=[d floatForKey:@"afs"];aim.max_distance=[d floatForKey:@"am"];aim.silent_distance=[d floatForKey:@"asd"];aim.smooth=[d floatForKey:@"asm"];aim.silent_smooth=[d floatForKey:@"ass"];aim.silent_fov=[d floatForKey:@"asfo"];aim.target_bone=(int)[d integerForKey:@"at"];aim.trigger_mode=(int)[d integerForKey:@"atm"];aim.silent_bone=(int)[d integerForKey:@"asb"];vis.boxes=[d boolForKey:@"vb"];vis.health=[d boolForKey:@"vh"];vis.skeleton=[d boolForKey:@"vs"];vis.names=[d boolForKey:@"vn"];vis.distance=[d boolForKey:@"vd"];vis.snapline=[d boolForKey:@"vsp"];vis.indicators=[d boolForKey:@"vi"];vis.indicator_fill=[d boolForKey:@"vif"];vis.indicator_size=[d floatForKey:@"visz"];vis.indicator_width=[d floatForKey:@"viw"];vis.indicator_distance=[d floatForKey:@"vid"];vis.self_skeleton=[d boolForKey:@"vss"];vis.draw_bots=[d boolForKey:@"vdb"];vis.line_width=[d floatForKey:@"vl"];itemEsp.vehicles=[d boolForKey:@"iv"];itemEsp.metro_chests=[d boolForKey:@"imc"];itemEsp.snow=[d boolForKey:@"is"];itemEsp.max_distance=[d floatForKey:@"im"];lootEsp.enabled=[d boolForKey:@"le"];lootEsp.weapons=[d boolForKey:@"lw"];lootEsp.attachments=[d boolForKey:@"la"];lootEsp.scopes=[d boolForKey:@"ls"];lootEsp.ammo=[d boolForKey:@"lam"];lootEsp.health=[d boolForKey:@"lh"];lootEsp.backpacks=[d boolForKey:@"lb"];lootEsp.helmets=[d boolForKey:@"lhl"];lootEsp.vests=[d boolForKey:@"lv"];lootEsp.metro_items=[d boolForKey:@"lm"];lootEsp.rare_only=[d boolForKey:@"lr"];lootEsp.max_distance=[d floatForKey:@"lmd"];mod_no_recoil=[d boolForKey:@"mnr"];mod_no_spread=[d boolForKey:@"mns"];mod_fast_shoot=[d boolForKey:@"mfs"];mod_boost_jump=[d boolForKey:@"mbj"];mod_jump_height=[d floatForKey:@"mjh"];mod_no_gravity=[d boolForKey:@"mng"];mod_fly_player=[d boolForKey:@"mfp"];mod_fly_speed=[d floatForKey:@"mfs2"];mod_car_fly=[d boolForKey:@"mcf"];mod_car_z=[d floatForKey:@"mcz"];mod_wide_view=[d boolForKey:@"mwv"];mod_fov_val=[d floatForKey:@"mfv"];mod_crosshair=[d boolForKey:@"mch"];if(aim.fov_size==0)aim.fov_size=120;if(aim.max_distance==0)aim.max_distance=300;if(aim.silent_distance==0)aim.silent_distance=300;if(aim.smooth==0)aim.smooth=2.5f;if(aim.silent_fov==0)aim.silent_fov=90;if(aim.silent_smooth==0)aim.silent_smooth=1.0f;if(vis.indicator_size==0)vis.indicator_size=20;if(vis.indicator_width==0)vis.indicator_width=50;if(vis.indicator_distance==0)vis.indicator_distance=180;if(vis.line_width==0)vis.line_width=1.5f;if(itemEsp.max_distance==0)itemEsp.max_distance=200;if(lootEsp.max_distance==0)lootEsp.max_distance=150;if(mod_jump_height==0)mod_jump_height=650.0f;if(mod_fly_speed==0)mod_fly_speed=4.0f;if(mod_car_z==0)mod_car_z=250.0f;if(mod_fov_val==0)mod_fov_val=105.0f;SyncHideRecord();}

void RenderESP(AHUD* hud,int w,int h){@try{if(!tslFont){GetFullWorld();if(!tslFont)return;}auto s=(UGameplayStatics*)UGameplayStatics::StaticClass();auto world=GetFullWorld();ASTExtraPlayerController* pc=nullptr;if(world&&world->NetDriver&&world->NetDriver->ServerConnection)pc=(ASTExtraPlayerController*)world->NetDriver->ServerConnection->PlayerController;if(!pc)return;std::vector<ASTExtraPlayerCharacter*>pl;GetAllActorsInGame(pl);ASTExtraPlayerCharacter*lp=nullptr;for(auto p:pl)if(p&&p->PlayerKey==pc->PlayerKey){lp=p;break;}if(!lp)return;g_LocalPlayer=lp;g_PlayerController=pc;ApplyMemoryMods(hud,w,h,lp,pc);bool hasWeapon=HasWeaponEquipped();auto wm=lp->WeaponManagerComponent;if(wm&&aim.silent){auto slot=wm->GetCurrentUsingPropSlot();if((int)slot.GetValue()>=1&&(int)slot.GetValue()<=3){auto cw=(ASTExtraShootWeapon*)wm->CurrentWeaponReplicated;if(cw){if(cw->ShootWeaponComponent){auto sc=cw->ShootWeaponComponent;if(sc){auto vt=*(void***)sc;if(vt&&vt[174]!=(void*)HookedShootEvent){orig_shoot_event=(decltype(orig_shoot_event))vt[174];vt[174]=(void*)HookedShootEvent;}}}if(cw->IsA(ASTExtraWeapon::StaticClass())){auto vt2=*(void***)cw;if(vt2&&vt2[235]!=(void*)HookedThrowGrenade){orig_throw_grenade=(decltype(orig_throw_grenade))vt2[235];vt2[235]=(void*)HookedThrowGrenade;}if(vt2&&vt2[236]!=(void*)HookedShootUnderbarrel){orig_shoot_underbarrel=(decltype(orig_shoot_underbarrel))vt2[236];vt2[236]=(void*)HookedShootUnderbarrel;}}}}}if(vis.self_skeleton)DrawSkeleton(hud,lp,pc,s,FLinearColor(1,1,1,0.5f));if(aim.grenade_warning){std::vector<ASTExtraGrenadeBase*>gs;GetAllActorsInGame(gs);for(auto g:gs){if(!g||g->bHidden||g->GetDistanceTo(lp)/100.f>15)continue;if(!g->HasBeenThrowedOut())continue;FVector2D sp;if(s->ProjectWorldToScreen(pc,g->K2_GetActorLocation(),false,&sp)){int id=g->ItemDefineID.TypeSpecificID;std::wstring nm=(id==602002)?L"smoke":(id==602003)?L"fire":(id==602004||id==602005)?L"nade":L"grenade";if(g->GetDistanceTo(lp)/100.f<10){tslFont->LegacyFontSize=22;DrawText(hud,FString(nm+L" near"),FVector2D(w/2,h-40),FLinearColor(1,0,0,1),true);}tslFont->LegacyFontSize=11;DrawText(hud,FString(nm),FVector2D(sp.X,sp.Y-18),FLinearColor(1,1,1,1),true);DrawFOVCircle(hud,sp.X,sp.Y,12,FLinearColor(1,0,0,0.6f));}}}enemyCount=0;for(auto e:pl){if(!e||(!vis.draw_bots&&e->bEnsure)||e->PlayerKey==lp->PlayerKey||e->TeamID==lp->TeamID||e->bDead||e->bHidden)continue;enemyCount++;float dist=e->GetDistanceTo(lp)/100.f;if(dist>400||!e->Mesh||!e->RootComponent)continue;bool visb=pc->LineOfSightTo(e,FVector(0,0,0),true);float hp=e->Health/e->HealthMax;FLinearColor hpCol=visb?(hp>0.6f?FLinearColor(0,1,0,1):(hp>0.3f?FLinearColor(1,1,0,1):FLinearColor(1,0,0,1))):FLinearColor(1,1,1,1);FVector head=e->GetBonePos("Head",FVector(0,0,0));FVector foot=e->GetBonePos("foot_l",FVector(0,0,0));head.Z+=10;FVector2D hs,fs;if(s->ProjectWorldToScreen(pc,head,false,&hs)&&s->ProjectWorldToScreen(pc,foot,false,&fs)){float bh=fabs(hs.Y-fs.Y);if(bh<1)continue;float bw=bh*0.52f;float bx=hs.X-bw/2;float by=hs.Y;FLinearColor skelCol=FLinearColor(vis.skeleton_color[0],vis.skeleton_color[1],vis.skeleton_color[2],vis.skeleton_color[3]);if(!visb){skelCol=FLinearColor(0.3f,0.3f,0.3f,1);}if(vis.skeleton)DrawSkeleton(hud,e,pc,s,skelCol);if(vis.health){float barW=40,barH=5;DrawLine(hud,FVector2D(hs.X-barW/2-1,by-12),FVector2D(hs.X+barW/2+1,by-12),barH+2,FLinearColor(0,0,0,1));if(hp>0)DrawLine(hud,FVector2D(hs.X-barW/2,by-12),FVector2D(hs.X-barW/2+barW*hp,by-12),barH,hpCol);}if(vis.snapline)DrawLine(hud,FVector2D(w/2,135),FVector2D(hs.X,by-20),vis.line_width,FLinearColor(vis.snapline_color[0],vis.snapline_color[1],vis.snapline_color[2],vis.snapline_color[3]));if(vis.boxes){float lw=vis.line_width;float bo=lw*1.5f;FLinearColor bc=FLinearColor(vis.box_color[0],vis.box_color[1],vis.box_color[2],vis.box_color[3]);DrawLine(hud,FVector2D(bx-bo,by-bo),FVector2D(bx+bw+bo,by-bo),bo,FLinearColor(0,0,0,1));DrawLine(hud,FVector2D(bx-bo,by+bh+bo),FVector2D(bx+bw+bo,by+bh+bo),bo,FLinearColor(0,0,0,1));DrawLine(hud,FVector2D(bx-bo,by-bo),FVector2D(bx-bo,by+bh+bo),bo,FLinearColor(0,0,0,1));DrawLine(hud,FVector2D(bx+bw+bo,by-bo),FVector2D(bx+bw+bo,by+bh+bo),bo,FLinearColor(0,0,0,1));DrawLine(hud,FVector2D(bx,by),FVector2D(bx+bw,by),lw,bc);DrawLine(hud,FVector2D(bx,by+bh),FVector2D(bx+bw,by+bh),lw,bc);DrawLine(hud,FVector2D(bx,by),FVector2D(bx,by+bh),lw,bc);DrawLine(hud,FVector2D(bx+bw,by),FVector2D(bx+bw,by+bh),lw,bc);DrawLine(hud,FVector2D(bx+bo,by+bo),FVector2D(bx+bw-bo,by+bo),bo,FLinearColor(0,0,0,1));DrawLine(hud,FVector2D(bx+bo,by+bh-bo),FVector2D(bx+bw-bo,by+bh-bo),bo,FLinearColor(0,0,0,1));DrawLine(hud,FVector2D(bx+bo,by+bo),FVector2D(bx+bo,by+bh-bo),bo,FLinearColor(0,0,0,1));DrawLine(hud,FVector2D(bx+bw-bo,by+bo),FVector2D(bx+bw-bo,by+bh-bo),bo,FLinearColor(0,0,0,1));}if(vis.names){tslFont->LegacyFontSize=13;std::wstring nm=e->bEnsure?L"bot":(e->PlayerName.IsValid()?std::wstring(e->PlayerName.ToWString()):L"player");DrawText(hud,FString(nm),FVector2D(hs.X,by+bh+4),FLinearColor(1,1,1,1),true);}if(vis.distance){tslFont->LegacyFontSize=11;DrawText(hud,FString(std::to_wstring((int)dist)+L"m"),FVector2D(hs.X,by+bh+18),FLinearColor(1,1,1,1),true);}}if(vis.indicators){FVector ePos=e->K2_GetActorLocation();FVector lPos=lp->K2_GetActorLocation();FVector dir=ePos-lPos;float yaw=atan2(dir.Y,dir.X);float a=yaw-pc->PlayerCameraManager->CameraCache.POV.Rotation.Yaw*0.0174533f;float x=w/2+vis.indicator_distance*sin(a);float y=h/2-vis.indicator_distance*cos(a);float isz=vis.indicator_size;x=std::clamp<float>(x,isz+10,w-isz-10);y=std::clamp<float>(y,isz+10,h-isz-10);float angleToCenter=atan2(y-h/2,x-w/2);DrawTriangleIndicatorCanvas(hud,x,y,isz,vis.indicator_width,angleToCenter,FLinearColor(vis.indicator_color[0],vis.indicator_color[1],vis.indicator_color[2],vis.indicator_color[3]),vis.indicator_fill);tslFont->LegacyFontSize=12;DrawText(hud,FString(std::to_wstring((int)dist)+L"m"),FVector2D(x,y+isz+4),FLinearColor(1,1,1,1),true);}}tslFont->LegacyFontSize=10;std::vector<ASTExtraGrenadeBase*>grens;GetAllActorsInGame(grens);for(auto g:grens){if(!g||g->bHidden||g->GetDistanceTo(lp)/100.f>lootEsp.max_distance||!g->HasBeenThrowedOut())continue;FVector2D sp;if(!s->ProjectWorldToScreen(pc,g->K2_GetActorLocation(),false,&sp))continue;int gid=g->ItemDefineID.TypeSpecificID;std::wstring gnm=(gid==602002||gid==602009)?L"smoke":(gid==602003||gid==602010)?L"fire":(gid==602004||gid==602005||gid==602001)?L"nade":(gid==602006)?L"c4":L"grenade";FLinearColor gcol=(gid==602002||gid==602009)?FLinearColor(1,1,0,1):FLinearColor(1,0,0,1);DrawFOVCircle(hud,sp.X,sp.Y,15,gcol);DrawText(hud,FString(gnm+L" "+std::to_wstring((int)(g->GetDistanceTo(lp)/100.f))+L"m"),FVector2D(sp.X,sp.Y+18),FLinearColor(1,1,0.5f,1),true);}if(itemEsp.vehicles){std::vector<ASTExtraVehicleBase*>vehs;GetAllActorsInGame(vehs);for(auto v:vehs){if(!v||v->bHidden||v->GetDistanceTo(lp)/100.f>itemEsp.max_distance)continue;FVector2D sp;if(!s->ProjectWorldToScreen(pc,v->K2_GetActorLocation(),false,&sp))continue;float vhp=UAIUtilsLibrary::GetVehicleHP(v);float vhpmax=UAIUtilsLibrary::GetVehicleHPMax(v);float hpRatio=(vhpmax>0)?(vhp/vhpmax):1.f;if(hpRatio<0)hpRatio=0;float barW=40,barH=5;DrawLine(hud,FVector2D(sp.X-barW/2,sp.Y-18),FVector2D(sp.X+barW/2,sp.Y-18),barH+2,FLinearColor(0,0,0,1));if(hpRatio>0)DrawLine(hud,FVector2D(sp.X-barW/2,sp.Y-18),FVector2D(sp.X-barW/2+barW*hpRatio,sp.Y-18),barH,FLinearColor(0,1,0,1));DrawText(hud,FString(std::to_wstring((int)(v->GetDistanceTo(lp)/100.f))+L"m"),FVector2D(sp.X,sp.Y-11),FLinearColor(1,1,1,1),true);}}if(itemEsp.metro_chests){float msq=lootEsp.max_distance*100;std::vector<APickUpListWrapperActor*>plw;GetAllActorsInGame(plw);for(auto a:plw){if(!a||a->bHidden)continue;float dist=a->GetDistanceTo(lp);if(dist>msq)continue;FVector2D sp;if(!s->ProjectWorldToScreen(pc,a->K2_GetActorLocation(),false,&sp))continue;float bw=50,bh=14,barW=50,barH=4;float ratio=fmax(0,1.0f-(dist/msq));DrawLine(hud,FVector2D(sp.X-barW/2,sp.Y+bh/2+6),FVector2D(sp.X+barW/2,sp.Y+bh/2+6),barH+2,FLinearColor(0,0,0,1));if(ratio>0)DrawLine(hud,FVector2D(sp.X-barW/2,sp.Y+bh/2+6),FVector2D(sp.X-barW/2+barW*ratio,sp.Y+bh/2+6),barH,FLinearColor(0,0.7f,1,0.9f));}}if(lootEsp.enabled){float msq=lootEsp.max_distance*100;std::vector<APickUpWrapperActor*>ws;GetAllActorsInGame(ws);for(auto w:ws){if(!w||w->bHidden)continue;float dist=w->GetDistanceTo(lp);if(dist>msq)continue;FVector2D sp;if(!s->ProjectWorldToScreen(pc,w->K2_GetActorLocation(),false,&sp))continue;int id=w->DefineID.TypeSpecificID;if(id==0||(lootEsp.rare_only&&id<106001&&id<203004))continue;std::wstring nm=GetItemNameFromID(id);bool show=(lootEsp.weapons&&id>=101001&&id<200000)||(lootEsp.attachments&&id>=201001&&id<203000)||(lootEsp.scopes&&id>=203001&&id<204000)||(lootEsp.ammo&&id>=301001&&id<400000)||(lootEsp.health&&id>=601001&&id<602000)||(lootEsp.backpacks&&(id>=501001&&id<=501006))||(lootEsp.helmets&&(id>=502001&&id<=502006))||(lootEsp.vests&&(id>=503001&&id<=503006))||(lootEsp.metro_items&&id>=106001);if(show){tslFont->LegacyFontSize=10;DrawText(hud,FString(nm),sp,FLinearColor(1,1,1,1),true);if(vis.distance)DrawText(hud,FString(std::to_wstring((int)(dist/100.f))+L"m"),FVector2D(sp.X,sp.Y+12),FLinearColor(1,1,1,1),true);}}}tslFont->LegacyFontSize=26;DrawText(hud,FString(std::to_wstring(enemyCount)),FVector2D(w/2,85),FLinearColor(1,1,1,1),true);tslFont->LegacyFontSize=13;if(aim.show_fov)DrawFOVCircle(hud,w/2,h/2,aim.fov_size,FLinearColor(1,1,1,0.3f));if(aim.silent_show_fov)DrawFOVCircle(hud,w/2,h/2,aim.silent_fov,FLinearColor(1,0,0,0.3f));if(ShouldAimTrigger(lp)&&hasWeapon&&g_LocalPlayer&&g_PlayerController){FRotator tr;ASTExtraPlayerCharacter* t=FindBestTarget(aim.fov_size,aim.max_distance,aim.target_bone,aim.vis_check,aim.closest_priority,tr);if(t){bool visb=g_PlayerController->LineOfSightTo(t,FVector(0,0,0),true);const char* bn=aim.target_bone==0?"Head":(aim.target_bone==1?"neck_01":(aim.target_bone==2?"spine_03":"pelvis"));FVector tp=t->GetBonePos(bn,FVector(0,0,0));FVector camPos=GetCameraLocation(g_PlayerController);if(aim.prediction)PredictTarget(tp,t,camPos);FRotator targetRot=UKismetMathLibrary::Conv_VectorToRotator(tp-camPos);NormalizeAngles(targetRot);FVector2D ts;if(visb&&s->ProjectWorldToScreen(g_PlayerController,tp,false,&ts))DrawLine(hud,FVector2D(w/2,h/2),ts,vis.line_width,FLinearColor(vis.snapline_color[0],vis.snapline_color[1],vis.snapline_color[2],vis.snapline_color[3]));if(visb){FRotator camRot=g_PlayerController->PlayerCameraManager->CameraCache.POV.Rotation;float pitchDiff=targetRot.Pitch-camRot.Pitch;float yawDiff=targetRot.Yaw-camRot.Yaw;while(yawDiff>180)yawDiff-=360;while(yawDiff<-180)yawDiff+=360;float sVal=fmax(aim.smooth,1.0f);g_LocalPlayer->AddControllerYawInput(yawDiff/sVal);g_LocalPlayer->AddControllerPitchInput(pitchDiff/sVal);}}}if(aim.silent&&g_LocalPlayer&&g_PlayerController){FRotator tr;ASTExtraPlayerCharacter* st=FindBestTarget(aim.silent_fov,aim.silent_distance,aim.silent_bone,aim.silent_vis_check,aim.closest_priority,tr);if(st&&g_PlayerController->LineOfSightTo(st,FVector(0,0,0),true)){const char* bn=aim.silent_bone==0?"Head":(aim.silent_bone==1?"neck_01":(aim.silent_bone==2?"spine_03":"pelvis"));FVector tp=st->GetBonePos(bn,FVector(0,0,0));FVector2D ts;if(s->ProjectWorldToScreen(g_PlayerController,tp,false,&ts))DrawLine(hud,FVector2D(w/2,h/2),ts,1.f,FLinearColor(vis.silent_color[0],vis.silent_color[1],vis.silent_color[2],vis.silent_color[3]));}}}@catch(...){}}

void HookedProcessEvent(UObject* o,UFunction* f,void* a){@try{if(f&&f->GetFullName().find(ENCRYPT("Function Engine.HUD.ReceiveDrawHUD"))!=std::string::npos){if(auto h=(AHUD*)o){auto p=(AHUD_ReceiveDrawHUD_Params*)a;if(p)RenderESP(h,p->SizeX,p->SizeY);}}if(orig_process_event)orig_process_event(o,f,a);}@catch(...){if(orig_process_event)orig_process_event(o,f,a);}}

// ===================== FIX 5: InstallHooks tek flag =====================
static bool g_hooksInstalled = false;
void InstallHooks(){
    @try{
        if(g_hooksInstalled) return;
        auto arr=(FUObjectArray*)GetGlobalObjectsOffset();
        auto objs=arr->ObjObjects;
        bool any = false;
        for(int i=0;i<objs.Num();i++){
            @try{
                if(auto o=objs.GetByIndex(i);o&&(o->IsA(AHUD::StaticClass())||o->IsA(ASTExtraPlayerController::StaticClass()))){
                    auto vt=*(void***)o;
                    if(vt&&vt[76]!=(void*)HookedProcessEvent){
                        orig_process_event=(decltype(orig_process_event))vt[76];
                        vt[76]=(void*)HookedProcessEvent;
                        any = true;
                    }
                }
            }@catch(...){}
        }
        if(any) g_hooksInstalled = true;
        // Bir kez daha dene (yeni actor spawn olmuş olabilir)
        if(!g_hooksInstalled){
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC),dispatch_get_main_queue(),^{InstallHooks();});
        }
    }@catch(...){}
}

@implementation ImGuiDrawView

+ (void)load{
    LoadSettings();
    FName::GNames=GetGlobalNames();
    int tries=0;
    while(!FName::GNames && tries<50){ FName::GNames=GetGlobalNames(); usleep(100000); tries++; }
    UObject::GUObjectArray=(FUObjectArray*)GetGlobalObjectsOffset();
    tries=0;
    while(!UObject::GUObjectArray && tries<50){ UObject::GUObjectArray=(FUObjectArray*)GetGlobalObjectsOffset(); usleep(100000); tries++; }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC),dispatch_get_main_queue(),^{InstallHooks();});
}
+ (void)showChange:(BOOL)o{menu_open=o;}
+ (BOOL)isMenuShowing{return menu_open;}

- (instancetype)init{self=[super init];if(self){_device=MTLCreateSystemDefaultDevice();_commandQueue=[_device newCommandQueue];IMGUI_CHECKVERSION();ImGui::CreateContext();ImGuiIO& io=ImGui::GetIO();io.Fonts->AddFontFromMemoryTTF(museo500_binary,sizeof(museo500_binary),14);static const ImWchar icon_ranges[]={ICON_MIN_FA,ICON_MAX_FA,0};ImFontConfig icons_config;icons_config.MergeMode=true;icons_config.PixelSnapH=true;io.Fonts->AddFontFromMemoryTTF(&font_awesome_binary,sizeof(font_awesome_binary),13,&icons_config,icon_ranges);io.Fonts->AddFontFromMemoryTTF(museo900_binary,sizeof(museo900_binary),28);ImGui::StyleColorsDark();ImGui::GetStyle().ScaleAllSizes(0.85f);ImGui_ImplMetal_Init(_device);LoadWatermarkTexture(_device);}return self;}
- (void)loadView{self.view=[[MTKView alloc]initWithFrame:CGRectMake(0,0,[UIScreen mainScreen].bounds.size.width,[UIScreen mainScreen].bounds.size.height)];}
- (void)viewDidLoad{[super viewDidLoad];self.mtkView=(MTKView*)self.view;self.mtkView.device=self.device;self.mtkView.delegate=self;self.mtkView.clearColor=MTLClearColorMake(0,0,0,0);self.mtkView.backgroundColor=[UIColor clearColor];}

- (BOOL)pointInMenuOrLogo:(CGPoint)p {
    if (menu_open && !CGRectIsEmpty(g_MenuRect) && CGRectContainsPoint(g_MenuRect, p)) return YES;
    if (g_Watermark && !CGRectIsEmpty(g_LogoRect) && CGRectContainsPoint(g_LogoRect, p)) return YES;
    return NO;
}

- (void)updateIOWithTouchEvent:(UIEvent*)e{
    UITouch* t=e.allTouches.anyObject;
    CGPoint p=[t locationInView:self.view];
    BOOL hit=[self pointInMenuOrLogo:p];
    [self.view setUserInteractionEnabled:(menu_open || hit)];
    ImGuiIO& io=ImGui::GetIO();
    io.MousePos=ImVec2(p.x,p.y);
    BOOL act=NO;
    for(UITouch* touch in e.allTouches){
        if(touch.phase!=UITouchPhaseEnded&&touch.phase!=UITouchPhaseCancelled){act=YES;break;}
    }
    io.MouseDown[0]=(hit || menu_open) ? act : NO;
}
- (void)touchesBegan:(NSSet<UITouch*>*)t withEvent:(UIEvent*)e{[self updateIOWithTouchEvent:e];}
- (void)touchesMoved:(NSSet<UITouch*>*)t withEvent:(UIEvent*)e{[self updateIOWithTouchEvent:e];}
- (void)touchesCancelled:(NSSet<UITouch*>*)t withEvent:(UIEvent*)e{[self updateIOWithTouchEvent:e];}
- (void)touchesEnded:(NSSet<UITouch*>*)t withEvent:(UIEvent*)e{[self updateIOWithTouchEvent:e];}

- (void)drawInMTKView:(MTKView*)view{@try{
    ImGuiIO& io=ImGui::GetIO();
    io.DisplaySize.x=view.bounds.size.width;
    io.DisplaySize.y=view.bounds.size.height;
    io.DisplayFramebufferScale=ImVec2(view.window.screen.nativeScale,view.window.screen.nativeScale);
    io.DeltaTime=1.0f/60.0f;
    [self.view setUserInteractionEnabled:(menu_open || g_Watermark)];

    if (!g_LogoTex && _device) LoadWatermarkTexture(_device);

    id<MTLCommandBuffer> cb=[self.commandQueue commandBuffer];
    MTLRenderPassDescriptor* rpd=view.currentRenderPassDescriptor;
    if(rpd){
        id<MTLRenderCommandEncoder> re=[cb renderCommandEncoderWithDescriptor:rpd];
        [re pushDebugGroup:@"ImGui"];
        ImGui_ImplMetal_NewFrame(rpd);
        ImGui::NewFrame();

        g_MenuRect = CGRectZero;
        g_LogoRect = CGRectZero;

        if(menu_open){
            PushStyleVar(ImGuiStyleVar_WindowPadding,ImVec2(0,0));
            ImGui::Begin(ENCRYPT("SILENTICUM"),NULL,ImGuiWindowFlags_NoDecoration|ImGuiWindowFlags_NoBackground);
            auto window=GetCurrentWindow();
            auto draw=window->DrawList;
            auto pos=window->Pos;
            auto size=window->Size;
            g_MenuRect = CGRectMake(pos.x, pos.y, size.x, size.y);
            gui.m_anim=ImLerp(gui.m_anim,1.f,0.045f);
            SetWindowSize(ImVec2(690,500));
            draw->AddText(io.Fonts->Fonts[1],io.Fonts->Fonts[1]->FontSize,pos+ImVec2(170/2-io.Fonts->Fonts[1]->CalcTextSizeA(io.Fonts->Fonts[1]->FontSize,FLT_MAX,0,ENCRYPT("SILENTICUM")).x/2+1,20),gui.accent_color.to_im_color(),ENCRYPT("SILENTICUM"));
            draw->AddText(io.Fonts->Fonts[1],io.Fonts->Fonts[1]->FontSize,pos+ImVec2(170/2-io.Fonts->Fonts[1]->CalcTextSizeA(io.Fonts->Fonts[1]->FontSize,FLT_MAX,0,ENCRYPT("SILENTICUM")).x/2,20),GetColorU32(ImGuiCol_Text),ENCRYPT("SILENTICUM"));
            draw->AddLine(pos+ImVec2(0,size.y-50),pos+ImVec2(170,size.y-50),GetColorU32(ImGuiCol_WindowBg,0.5f));
            draw->AddText(pos+ImVec2(50,size.y-40),gui.text.to_im_color(),ENCRYPT("@shiedLess"));
            draw->AddText(pos+ImVec2(50,size.y-25),gui.text_disabled.to_im_color(),ENCRYPT("Till:"));
            draw->AddText(pos+ImVec2(50+CalcTextSize(ENCRYPT("Till: ")).x,size.y-25),gui.accent_color.to_im_color(),ENCRYPT("mywings"));
            SetCursorPos(ImVec2(10,70));
            BeginChild("##tabs",ImVec2(150,size.y-120));
            gui.group_title(ENCRYPT("Aimbot"));
            if(gui.tab(ICON_FA_CROSSHAIRS,ENCRYPT("Aim Bot"),gui.m_tab==0)&&gui.m_tab!=0)gui.m_tab=0;
            if(gui.tab(ICON_FA_GHOST,ENCRYPT("Advanced"),gui.m_tab==1)&&gui.m_tab!=1)gui.m_tab=1;
            if(gui.tab(ICON_FA_MOUSE,ENCRYPT("Legit Bot"),gui.m_tab==2)&&gui.m_tab!=2)gui.m_tab=2;
            Spacing(),Spacing(),Spacing();
            gui.group_title(ENCRYPT("Visuals"));
            if(gui.tab(ICON_FA_USER,ENCRYPT("Players"),gui.m_tab==3)&&gui.m_tab!=3)gui.m_tab=3;
            if(gui.tab(ICON_FA_PALLET,ENCRYPT("World"),gui.m_tab==4)&&gui.m_tab!=4)gui.m_tab=4;
            Spacing(),Spacing(),Spacing();
            gui.group_title(ENCRYPT("Miscellaneous"));
            if(gui.tab(ICON_FA_HAMMER,ENCRYPT("Main"),gui.m_tab==5)&&gui.m_tab!=5)gui.m_tab=5;
            if(gui.tab(ICON_FA_CODE,ENCRYPT("Scripts"),gui.m_tab==6)&&gui.m_tab!=6)gui.m_tab=6;
            EndChild();

            SetCursorPos(ImVec2(190,20));
            if(Button(ICON_FA_SAVE " Save",ImVec2(95,25))) SaveSettings();
            SetCursorPos(ImVec2(620,20));
            PushStyleColor(ImGuiCol_Button,ImVec4(0,0,0,0));
            PushStyleColor(ImGuiCol_ButtonHovered,ImVec4(0,0,0,0));
            PushStyleColor(ImGuiCol_ButtonActive,ImVec4(0,0,0,0));
            Button(ICON_FA_SEARCH,ImVec2(25,25));
            SameLine();
            SetCursorPos(ImVec2(650,20));
            Button(ICON_FA_COG,ImVec2(25,25));
            PopStyleColor(3);

            PushStyleVar(ImGuiStyleVar_ItemSpacing,ImVec2(8,8));
            SetCursorPos(ImVec2(185,81-(5*gui.m_anim)));
            float childHeight=size.y-110;
            BeginChild("##childs",ImVec2(size.x-200,childHeight),false,ImGuiWindowFlags_NoScrollbar);
            float groupWidth=GetWindowWidth()/2-GetStyle().ItemSpacing.x/2;
            float fullHeight=GetWindowHeight();
            float halfHeight=GetWindowHeight()/2-10;
            float smallHeight=GetWindowHeight()*0.7f;

            switch(gui.m_tab){
                case 0:
                    gui.group_box(ENCRYPT("Aim Bot"),ImVec2(groupWidth,halfHeight));{
                        ImGui::Checkbox(ENCRYPT("enable aimbot"),&aim.enabled);
                        ImGui::Checkbox(ENCRYPT("show fov"),&aim.show_fov);
                        ImGui::Checkbox(ENCRYPT("visible check"),&aim.vis_check);
                        ImGui::SliderFloat(ENCRYPT("fov size"),&aim.fov_size,0,500,"%.0f");
                        ImGui::SliderFloat(ENCRYPT("distance"),&aim.max_distance,0,400,"%.0f");
                    }gui.end_group_box();
                    SameLine();
                    gui.group_box(ENCRYPT("Smooth"),ImVec2(groupWidth,halfHeight));{
                        ImGui::SliderFloat(ENCRYPT("smooth"),&aim.smooth,1,10,"%.1f");
                        ImGui::Checkbox(ENCRYPT("prediction"),&aim.prediction);
                        const char* b[]={ENCRYPT("head"),ENCRYPT("neck"),ENCRYPT("chest"),ENCRYPT("pelvis")};
                        ImGui::Combo(ENCRYPT("bone"),&aim.target_bone,b,4);
                    }gui.end_group_box();
                    gui.group_box(ENCRYPT("Trigger"),ImVec2(groupWidth,halfHeight));{
                        const char* m[]={ENCRYPT("always"),ENCRYPT("on fire"),ENCRYPT("on ads"),ENCRYPT("both")};
                        ImGui::Combo(ENCRYPT("trigger"),&aim.trigger_mode,m,4);
                    }gui.end_group_box();
                    SameLine();
                    gui.group_box(ENCRYPT("Silent"),ImVec2(groupWidth,halfHeight));{
                        ImGui::Checkbox(ENCRYPT("enable silent"),&aim.silent);
                        ImGui::Checkbox(ENCRYPT("show silent fov"),&aim.silent_show_fov);
                        ImGui::SliderFloat(ENCRYPT("fov"),&aim.silent_fov,0,500,"%.0f");
                        ImGui::SliderFloat(ENCRYPT("distance"),&aim.silent_distance,0,400,"%.0f");
                        ImGui::Checkbox(ENCRYPT("visible check"),&aim.silent_vis_check);
                    }gui.end_group_box();
                    break;

                case 1:
                    gui.group_box(ENCRYPT("Protection"),ImVec2(groupWidth,smallHeight));{
                        ImGui::Checkbox(ENCRYPT("grenade warning"),&aim.grenade_warning);
                        ImGui::Checkbox(ENCRYPT("vehicle aim"),&aim.vehicle_aim);
                        ImGui::Checkbox(ENCRYPT("closest priority"),&aim.closest_priority);
                        if(ImGui::Checkbox(ENCRYPT("hide record"),&g_HideRecord)) SyncHideRecord();
                    }gui.end_group_box();
                    SameLine();
                    gui.group_box(ENCRYPT("Colors"),ImVec2(groupWidth,smallHeight));{
                        ImGui::ColorEdit4(ENCRYPT("box"),vis.box_color,ALPHA);
                        ImGui::ColorEdit4(ENCRYPT("skel"),vis.skeleton_color,ALPHA);
                        ImGui::ColorEdit4(ENCRYPT("line"),vis.snapline_color,ALPHA);
                        ImGui::ColorEdit4(ENCRYPT("ind"),vis.indicator_color,ALPHA);
                        ImGui::ColorEdit4(ENCRYPT("silent"),vis.silent_color,ALPHA);
                    }gui.end_group_box();
                    break;

                case 2:
                    gui.group_box(ENCRYPT("Legit Bot"),ImVec2(groupWidth,halfHeight));{
                        ImGui::SliderFloat(ENCRYPT("aim smooth"),&aim.smooth,1,10,"%.1f");
                        ImGui::SliderFloat(ENCRYPT("aim fov"),&aim.fov_size,0,500,"%.0f");
                    }gui.end_group_box();
                    SameLine();
                    gui.group_box(ENCRYPT("Settings"),ImVec2(groupWidth,halfHeight));{
                        const char* lb[]={ENCRYPT("head"),ENCRYPT("neck"),ENCRYPT("chest"),ENCRYPT("pelvis")};
                        ImGui::Combo(ENCRYPT("aim bone"),&aim.target_bone,lb,4);
                    }gui.end_group_box();
                    break;

                case 3:
                    gui.group_box(ENCRYPT("Player ESP"),ImVec2(groupWidth,halfHeight));{
                        ImGui::Checkbox(ENCRYPT("box"),&vis.boxes);
                        ImGui::Checkbox(ENCRYPT("health"),&vis.health);
                        ImGui::Checkbox(ENCRYPT("skeleton"),&vis.skeleton);
                        ImGui::Checkbox(ENCRYPT("name"),&vis.names);
                        ImGui::Checkbox(ENCRYPT("distance"),&vis.distance);
                        ImGui::Checkbox(ENCRYPT("snapline"),&vis.snapline);
                    }gui.end_group_box();
                    SameLine();
                    gui.group_box(ENCRYPT("Indicators"),ImVec2(groupWidth,halfHeight));{
                        ImGui::Checkbox(ENCRYPT("indicators"),&vis.indicators);
                        if(vis.indicators){
                            ImGui::Checkbox(ENCRYPT("fill"),&vis.indicator_fill);
                            ImGui::SliderFloat(ENCRYPT("size"),&vis.indicator_size,5,60,"%.0f");
                            ImGui::SliderFloat(ENCRYPT("width"),&vis.indicator_width,10,100,"%.0f");
                            ImGui::SliderFloat(ENCRYPT("dist"),&vis.indicator_distance,50,400,"%.0f");
                        }
                    }gui.end_group_box();
                    gui.group_box(ENCRYPT("Other ESP"),ImVec2(groupWidth,halfHeight));{
                        ImGui::Checkbox(ENCRYPT("self skeleton"),&vis.self_skeleton);
                        ImGui::Checkbox(ENCRYPT("draw bots"),&vis.draw_bots);
                        ImGui::SliderFloat(ENCRYPT("line width"),&vis.line_width,1.0f,5.0f,"%.1f");
                    }gui.end_group_box();
                    SameLine();
                    gui.group_box(ENCRYPT("Memory Mods"),ImVec2(groupWidth,halfHeight));{
                        ImGui::Checkbox(ENCRYPT("no recoil"),&mod_no_recoil);
                        ImGui::Checkbox(ENCRYPT("no spread"),&mod_no_spread);
                        ImGui::Checkbox(ENCRYPT("fast shoot"),&mod_fast_shoot);
                        ImGui::Checkbox(ENCRYPT("crosshair"),&mod_crosshair);
                        ImGui::Checkbox(ENCRYPT("boost jump"),&mod_boost_jump);
                        ImGui::SliderFloat(ENCRYPT("jump power"),&mod_jump_height,200.0f,2500.0f,"%.0f");
                        ImGui::Checkbox(ENCRYPT("no gravity"),&mod_no_gravity);
                        ImGui::Checkbox(ENCRYPT("fly player"),&mod_fly_player);
                        ImGui::SliderFloat(ENCRYPT("fly speed"),&mod_fly_speed,1.0f,15.0f,"%.1f");
                        ImGui::Checkbox(ENCRYPT("car fly"),&mod_car_fly);
                        ImGui::SliderFloat(ENCRYPT("car z"),&mod_car_z,50.0f,800.0f,"%.0f");
                        ImGui::Checkbox(ENCRYPT("wide view"),&mod_wide_view);
                        ImGui::SliderFloat(ENCRYPT("fov val"),&mod_fov_val,70.0f,135.0f,"%.0f");
                    }gui.end_group_box();
                    break;

                case 4:
                    gui.group_box(ENCRYPT("Vehicles"),ImVec2(groupWidth,halfHeight));{
                        ImGui::Checkbox(ENCRYPT("vehicles"),&itemEsp.vehicles);
                        ImGui::Checkbox(ENCRYPT("loot boxes"),&itemEsp.metro_chests);
                        ImGui::SliderFloat(ENCRYPT("max distance"),&itemEsp.max_distance,50,300,"%.0f");
                    }gui.end_group_box();
                    SameLine();
                    gui.group_box(ENCRYPT("Loot"),ImVec2(groupWidth,halfHeight));{
                        ImGui::Checkbox(ENCRYPT("enable loot"),&lootEsp.enabled);
                        ImGui::Checkbox(ENCRYPT("weapons"),&lootEsp.weapons);
                        ImGui::Checkbox(ENCRYPT("attachments"),&lootEsp.attachments);
                        ImGui::Checkbox(ENCRYPT("scopes"),&lootEsp.scopes);
                    }gui.end_group_box();
                    gui.group_box(ENCRYPT("Items"),ImVec2(groupWidth,halfHeight));{
                        ImGui::Checkbox(ENCRYPT("ammo"),&lootEsp.ammo);
                        ImGui::Checkbox(ENCRYPT("meds"),&lootEsp.health);
                        ImGui::Checkbox(ENCRYPT("backpacks"),&lootEsp.backpacks);
                        ImGui::Checkbox(ENCRYPT("helmets"),&lootEsp.helmets);
                        ImGui::Checkbox(ENCRYPT("vests"),&lootEsp.vests);
                    }gui.end_group_box();
                    SameLine();
                    gui.group_box(ENCRYPT("Metro"),ImVec2(groupWidth,halfHeight));{
                        ImGui::Checkbox(ENCRYPT("metro items"),&lootEsp.metro_items);
                        ImGui::Checkbox(ENCRYPT("rare only"),&lootEsp.rare_only);
                        ImGui::SliderFloat(ENCRYPT("loot distance"),&lootEsp.max_distance,50,200,"%.0f");
                    }gui.end_group_box();
                    break;

                case 5:
                    gui.group_box(ENCRYPT("Main"),ImVec2(groupWidth,fullHeight)){
                        ImGui::Checkbox(ENCRYPT("watermark"),&g_Watermark);
                        if(ImGui::Checkbox(ENCRYPT("hide record"),&g_HideRecord)) SyncHideRecord();
                    }gui.end_group_box();
                    SameLine();
                    gui.group_box(ENCRYPT("Info"),ImVec2(groupWidth,fullHeight)){}gui.end_group_box();
                    break;

                case 6:
                    gui.group_box(ENCRYPT("Scripts"),ImVec2(groupWidth,fullHeight)){
                        if(ImGui::Button(ENCRYPT("reset guest"), ImVec2(groupWidth-30, 55))){
                            ImGui::OpenPopup("Wait Message");
                            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ImGui::CloseCurrentPopup();});
                        }
                        if (ImGui::BeginPopupModal("Wait Message", NULL, ImGuiWindowFlags_AlwaysAutoResize)){
                            ImGui::Text("Guest account 5 seconds");
                            ImGui::EndPopup();
                            NSArray *paths = NSSearchPathForDirectoriesInDomains(NSLibraryDirectory, NSUserDomainMask, YES);
                            NSString *documentsDirectory = [paths objectAtIndex:0];
                            NSString *preferencesDirectory = [documentsDirectory stringByAppendingPathComponent:@"Preferences"];
                            NSFileManager *fileManager = [NSFileManager defaultManager];
                            NSError *error;
                            if (![fileManager fileExistsAtPath:preferencesDirectory]) {
                                [fileManager createDirectoryAtPath:preferencesDirectory withIntermediateDirectories:NO attributes:nil error:&error];
                                if (error) { NSLog(@"Error creating directory: %@", error.localizedDescription); return; }
                            }
                            NSString *bundleIdentifier = [[NSBundle mainBundle] bundleIdentifier];
                            NSUUID *uuid = [NSUUID UUID];
                            NSString *uuidString = [uuid UUIDString];
                            NSString *plistPath = [preferencesDirectory stringByAppendingPathComponent:[NSString stringWithFormat:@"%@.plist", bundleIdentifier]];
                            NSString *loginResultPath = [preferencesDirectory stringByAppendingPathComponent:@"loginResult.plist"];
                            [fileManager removeItemAtPath:plistPath error:nil];
                            [fileManager removeItemAtPath:loginResultPath error:nil];
                            NSMutableDictionary *preferencesDict = [[NSMutableDictionary alloc] init];
                            [preferencesDict setObject:uuidString forKey:@"com.tencent.imsdk.gid.1320"];
                            NSString *UDIDss = [NSString stringWithFormat:@"{%@}", uuidString];
                            [preferencesDict setObject:UDIDss forKey:@"Engine/Privacy/AnonymousID"];
                            [preferencesDict setObject:uuidString forKey:@"kLinkSessionUUID"];
                            [preferencesDict setObject:uuidString forKey:@"kUniqueSessionUUID"];
                            NSString *cacheDir = [preferencesDirectory stringByAppendingString:@"/"];
                            NSString *plistFileName = [NSString stringWithFormat:@"%@.plist", bundleIdentifier];
                            NSString *filePath = [cacheDir stringByAppendingPathComponent:plistFileName];
                            [preferencesDict writeToFile:filePath atomically:YES];
                        }
                    }gui.end_group_box();
                    SameLine();
                    gui.group_box(ENCRYPT("Config"),ImVec2(groupWidth,fullHeight)){}gui.end_group_box();
                    break;
            }
            EndChild();
            PopStyleVar(1);
            ImGui::End();
            PopStyleVar();
            // FIX 6: SaveSettings her frame değil — sadece Save butonunda
        }

        if (g_Watermark && !IsScreenCaptured()) {
            float lh = 86.0f;
            float lw = 210.0f;
            if (g_LogoTex && g_LogoSize.width > 0 && g_LogoSize.height > 0) {
                lw = lh * (float)(g_LogoSize.width / g_LogoSize.height);
            }
            float lx = (io.DisplaySize.x - lw) * 0.5f;
            float ly = 16.0f;
            g_LogoRect = CGRectMake(lx, ly, lw, lh);

            ImGui::SetNextWindowPos(ImVec2(lx, ly), ImGuiCond_Always);
            ImGui::SetNextWindowSize(ImVec2(lw, lh), ImGuiCond_Always);
            ImGui::PushStyleVar(ImGuiStyleVar_WindowPadding, ImVec2(0, 0));
            ImGui::PushStyleVar(ImGuiStyleVar_WindowBorderSize, 0.0f);
            ImGui::Begin("##wm_logo_win", NULL, ImGuiWindowFlags_NoDecoration | ImGuiWindowFlags_NoBackground | ImGuiWindowFlags_NoMove | ImGuiWindowFlags_NoScrollbar);
            ImVec2 wp = ImGui::GetWindowPos();
            if (g_LogoTex) {
                ImGui::GetWindowDrawList()->AddImage((ImTextureID)(__bridge void*)g_LogoTex, wp, ImVec2(wp.x + lw, wp.y + lh));
            } else {
                ImGui::GetWindowDrawList()->AddText(ImVec2(wp.x + 10, wp.y + 30), IM_COL32(255, 255, 255, 255), ENCRYPT("DARK IOS"));
            }
            if (ImGui::InvisibleButton("##wm_toggle_btn", ImVec2(lw, lh))) {
                menu_open = !menu_open;
            }
            ImGui::End();
            ImGui::PopStyleVar(2);
        }

        ImGui::Render();
        ImGui_ImplMetal_RenderDrawData(ImGui::GetDrawData(),cb,re);
        [re popDebugGroup];
        [re endEncoding];
        [cb presentDrawable:view.currentDrawable];
    }
    [cb commit];
}@catch(...){}}

- (void)mtkView:(MTKView*)view drawableSizeWillChange:(CGSize)size{}

@end
