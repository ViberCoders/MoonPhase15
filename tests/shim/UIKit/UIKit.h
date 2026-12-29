// Just enough of iOS to run MPStatus.m and MPSettings.m on Linux.
#import <Foundation/Foundation.h>
typedef const void *CFTypeRef; typedef const NSString *CFStringRef; typedef CFTypeRef CFPropertyListRef;
#define CFSTR(s) ((CFStringRef)@s)
#define ROOT_PATH_NS(x) x
#define kCFBooleanTrue ((CFTypeRef)[NSNumber numberWithBool:YES])
static inline id CFBridgingRelease(CFTypeRef r) { return (id)r; }
CFTypeRef CFPreferencesCopyAppValue(CFStringRef key, CFStringRef app);
void CFPreferencesSetAppValue(CFStringRef key, CFTypeRef value, CFStringRef app);
static inline BOOL CFPreferencesAppSynchronize(CFStringRef app) { return YES; }
#undef YES
#undef NO
#define YES 1
#define NO 0
#define NSAttachmentCharacter 0xFFFC
typedef NSRect CGRect; typedef NSSize CGSize; typedef NSPoint CGPoint; typedef double CGFloat_;
#define CGRectMake NSMakeRect
#define CGRectGetMinX(r) NSMinX(r)
#define CGRectGetMaxX(r) NSMaxX(r)
#define CGRectZero NSZeroRect
#define CGRectEqualToRect(a,b) NSEqualRects(a,b)
#ifndef CGFloat
#define CGFloat double
#endif
extern NSString *const NSFontAttributeName, *const NSForegroundColorAttributeName;

@interface UIColor : NSObject
+ (UIColor *)whiteColor;
+ (UIColor *)blackColor;
@end
@interface UIFont : NSObject { double _pointSize, _capHeight; }
@property double pointSize, capHeight;
@end
@interface UIImage : NSObject
@end
@interface NSTextAttachment : NSObject { UIImage *_image; CGRect _bounds; }
@property(retain) UIImage *image;
@property CGRect bounds;
@end
@interface NSAttributedString (Attach)
+ (NSAttributedString *)attributedStringWithAttachment:(NSTextAttachment *)a;
@end
@interface UIView : NSObject { UIView *_superview; NSMutableArray *_subviews; BOOL _hidden, _userInteractionEnabled; double _alpha; CGRect _frame; }
@property(retain) UIView *superview;
@property(retain) NSMutableArray *subviews;
@property BOOL hidden, userInteractionEnabled;
@property double alpha;
@property CGRect frame;
- (CGRect)bounds;
- (instancetype)initWithFrame:(CGRect)f;
- (void)addSubview:(UIView *)v;
- (BOOL)isDescendantOfView:(UIView *)v;
- (void)setNeedsLayout;
- (void)layoutSubviews;
- (void)invalidateIntrinsicContentSize;
@end
@interface UILabel : UIView
{ NSString *_text; NSAttributedString *_attributedText; UIFont *_font; UIColor *_textColor; }
@property(copy, nonatomic) NSString *text;
@property(retain, nonatomic) UIFont *font;
@property(retain, nonatomic) UIColor *textColor;
@property(retain, nonatomic) NSAttributedString *attributedText;
@end
@interface UIImageView : UIView { UIImage *_image; }
@property(retain) UIImage *image;
@end
