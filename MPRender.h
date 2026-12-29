#import <UIKit/UIKit.h>

// The moon as it is right now (or at a given phase), as a square picture.
// color is what the plain style draws with when "true colors" is off.
UIImage *MPMoonImage(double phase, CGFloat diameter, BOOL photo, UIColor *color);
// Equal settings give the very same object, so views can tell nothing changed.
double MPPhaseNow(void);
// The moon with one of the MPEffects animations over it, t from 0 to 1.
UIImage *MPEffectImage(UIImage *moon, int kind, double t);
