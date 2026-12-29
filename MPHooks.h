#import <Foundation/Foundation.h>

void MPHook(Class cls, SEL sel, IMP replacement, IMP *original);
BOOL MPLocked(void);
void MPStatusStart(void);
void MPStatusRefresh(void);
void MPLockStart(void);
void MPLockRefresh(void);
