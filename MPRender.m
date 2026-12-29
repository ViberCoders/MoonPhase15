#import "MPRender.h"
#import "MPMoon.h"
#import "MPEffects.h"
#import "MPSettings.h"
#import "MPShared.h"

// Where the moon's disc sits inside each 469 x 476 photo.
static const CGFloat kPhotoW = 469, kPhotoH = 476, kDiscX = 4, kDiscY = 7, kDisc = 462;
#define kSteps 48

double MPPhaseNow(void) {
	return MPPhase([[NSDate date] timeIntervalSince1970]);
}

static UIImage *MPPhoto(int frame) {
	static NSCache *cache;
	if (!cache) {
		cache = [[NSCache alloc] init];
		cache.countLimit = 8;
	}
	NSNumber *key = @(frame);
	UIImage *image = [cache objectForKey:key];
	if (image) return image;
	NSString *path = [MP_PHOTOS stringByAppendingPathComponent:[NSString stringWithFormat:@"%05d.jpg", frame]];
	image = [UIImage imageWithContentsOfFile:path];
	if (image) [cache setObject:image forKey:key];
	return image;
}

static void MPDrawPhoto(CGContextRef ctx, UIImage *photo, CGFloat d) {
	CGContextAddEllipseInRect(ctx, CGRectMake(0, 0, d, d));
	CGContextClip(ctx);
	CGFloat s = d / kDisc;
	[photo drawInRect:CGRectMake(-kDiscX * s, -kDiscY * s, kPhotoW * s, kPhotoH * s)];
}

static void MPDrawShape(CGContextRef ctx, double phase, CGFloat d, UIColor *color) {
	CGFloat line = MAX(d * 0.06, 0.75), r = d / 2;
	CGRect disc = CGRectInset(CGRectMake(0, 0, d, d), line / 2, line / 2);
	UIColor *ink = color ?: [UIColor whiteColor];
	CGContextSetFillColorWithColor(ctx, [UIColor blackColor].CGColor);
	CGContextFillEllipseInRect(ctx, CGRectMake(0, 0, d, d));
	CGContextSetFillColorWithColor(ctx, [UIColor whiteColor].CGColor);
	double x[2 * kSteps], y[2 * kSteps];
	MPOutline(phase, kSteps, x, y);
	CGContextBeginPath(ctx);
	for (int i = 0; i < 2 * kSteps; i++) {
		CGFloat px = r + x[i] * r, py = r + y[i] * r;
		if (i == 0) CGContextMoveToPoint(ctx, px, py);
		else CGContextAddLineToPoint(ctx, px, py);
	}
	CGContextClosePath(ctx);
	CGContextFillPath(ctx);
	// A thin ring, so a new moon can still be seen.
	CGContextSetStrokeColorWithColor(ctx, [ink colorWithAlphaComponent:0.6].CGColor);
	CGContextSetLineWidth(ctx, line);
	CGContextStrokeEllipseInRect(ctx, disc);
}

UIImage *MPMoonImage(double phase, CGFloat d, BOOL photo, UIColor *color) {
	if (d <= 0) return nil;
	static NSCache *made;
	if (!made) {
		made = [[NSCache alloc] init];
		made.countLimit = 40;
	}
	NSString *key = [NSString stringWithFormat:@"%d %.2f %d %d %@", MPFrame(phase), d, photo, MP.south, color];
	UIImage *ready = [made objectForKey:key];
	if (ready) return ready;
	UIImage *picture = photo ? MPPhoto(MPFrame(phase)) : nil;
	UIGraphicsBeginImageContextWithOptions(CGSizeMake(d, d), NO, 0);
	CGContextRef ctx = UIGraphicsGetCurrentContext();
	// Seen from the south, the moon is upside down.
	if (MP.south) {
		CGContextTranslateCTM(ctx, d, d);
		CGContextScaleCTM(ctx, -1, -1);
	}
	if (picture) MPDrawPhoto(ctx, picture, d);
	else MPDrawShape(ctx, phase, d, color);    // also covers a missing photo
	UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	// A photo that failed to load isn't remembered, so it is tried again.
	if (image && (picture || !photo)) [made setObject:image forKey:key];
	return image;
}

// The size of the disc being drawn on. Only used on the main thread.
static CGFloat sSide;

static UIColor *MPColor(int rgb, double alpha) {
	return [UIColor colorWithRed:(rgb >> 16) / 255.0 green:(rgb >> 8 & 255) / 255.0 blue:(rgb & 255) / 255.0 alpha:alpha];
}

static void MPPoly(const double *xy, int points, int rgb, double alpha) {
	CGContextRef ctx = UIGraphicsGetCurrentContext();
	CGContextBeginPath(ctx);
	CGContextMoveToPoint(ctx, xy[0] * sSide, xy[1] * sSide);
	for (int i = 1; i < points; i++) CGContextAddLineToPoint(ctx, xy[2 * i] * sSide, xy[2 * i + 1] * sSide);
	CGContextClosePath(ctx);
	CGContextSetFillColorWithColor(ctx, MPColor(rgb, alpha).CGColor);
	CGContextFillPath(ctx);
}

static void MPLine(double x1, double y1, double x2, double y2, double width, int rgb, double alpha) {
	CGContextRef ctx = UIGraphicsGetCurrentContext();
	CGContextSetStrokeColorWithColor(ctx, MPColor(rgb, alpha).CGColor);
	CGContextSetLineWidth(ctx, width * sSide);
	CGContextSetLineCap(ctx, kCGLineCapRound);
	CGContextBeginPath(ctx);
	CGContextMoveToPoint(ctx, x1 * sSide, y1 * sSide);
	CGContextAddLineToPoint(ctx, x2 * sSide, y2 * sSide);
	CGContextStrokePath(ctx);
}

static void MPTint(double x, double y, double r, int rgb, double amount) {
	CGContextRef ctx = UIGraphicsGetCurrentContext();
	CGContextSaveGState(ctx);
	CGContextSetBlendMode(ctx, kCGBlendModeMultiply);
	CGContextSetFillColorWithColor(ctx, MPColor(rgb, amount).CGColor);
	CGContextFillEllipseInRect(ctx, CGRectMake((x - r) * sSide, (y - r) * sSide, 2 * r * sSide, 2 * r * sSide));
	CGContextRestoreGState(ctx);
}

UIImage *MPEffectImage(UIImage *moon, int kind, double t) {
	if (!moon) return nil;
	sSide = moon.size.width;
	static const MPCanvas canvas = { MPPoly, MPLine, MPTint };
	UIGraphicsBeginImageContextWithOptions(moon.size, NO, 0);
	CGContextRef ctx = UIGraphicsGetCurrentContext();
	[moon drawAtPoint:CGPointZero];
	CGContextAddEllipseInRect(ctx, CGRectMake(0, 0, sSide, sSide));
	CGContextClip(ctx);
	MPEffectTint(kind, t, &canvas);
	CGContextSetAlpha(ctx, MPEffectFade(t));
	CGContextBeginTransparencyLayer(ctx, NULL);
	MPEffectShapes(kind, t, &canvas);
	CGContextEndTransparencyLayer(ctx);
	UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	return image;
}
