#import <Foundation/Foundation.h>

typedef struct {
	BOOL enabled, lock, lockPhoto, barPhoto, lockBar, hideBars, south, left, headsUp, details, showName, showLit, showNext, showRise, showDays, hasPlace, animations;
	double size, vertical, horizontal, opacity, lat, lon;
} MPSettings;

extern MPSettings MP;

void MPLoadSettings(void);
// Once: carries settings over from the older tweaks.
void MPMigrate(double screenWidth);
// The pure part of that: old settings in, new keys and values out.
NSDictionary *MPConvert(NSDictionary *rainwolf, NSDictionary *planet, double screenWidth);
