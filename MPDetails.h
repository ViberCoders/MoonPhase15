#import <UIKit/UIKit.h>

// The card shown by holding the Lock Screen moon.
void MPShowDetails(UIView *moon);
void MPHideDetails(void);
// The "Full ... Moon tonight" label under the moon. No moon, no label.
void MPPlaceHeadsUp(UIView *clock, UIView *moon);
