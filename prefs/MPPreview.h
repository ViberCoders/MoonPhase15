#import <UIKit/UIKit.h>

// A stand-in Lock Screen over Settings, with the moon at its real size and place.
@interface MPPreview : NSObject
// The values of the four sliders.
+ (void)showIn:(UIWindow *)window size:(double)size down:(double)down across:(double)across opacity:(double)opacity;
// Plays one of the MPEffects animations, large, in the middle.
+ (void)play:(int)kind super:(int)super in:(UIWindow *)window;
// Fades out after 1.5 seconds.
+ (void)releaseSoon;
+ (void)dismiss;
@end
