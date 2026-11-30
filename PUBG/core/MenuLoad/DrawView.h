#import <UIKit/UIKit.h>
#import <MetalKit/MetalKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface ImGuiDrawView : UIViewController <MTKViewDelegate>

@property (nonatomic, strong, nullable) id<MTLDevice> device;
@property (nonatomic, strong, nullable) id<MTLCommandQueue> commandQueue;
@property (nonatomic, strong, nullable) MTKView *mtkView;

+ (void)showChange:(BOOL)open;
+ (BOOL)isMenuShowing;
- (void)updateIOWithTouchEvent:(nullable UIEvent *)event;

@end

NS_ASSUME_NONNULL_END
