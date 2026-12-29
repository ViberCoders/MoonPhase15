// GCC's runtime has no associated objects, so the test brings its own.
#include_next <objc/runtime.h>
#ifndef SHIM_ASSOC
#define SHIM_ASSOC
#define OBJC_ASSOCIATION_RETAIN_NONATOMIC 1
#define OBJC_ASSOCIATION_COPY_NONATOMIC 3
void objc_setAssociatedObject(id object, const void *key, id value, int policy);
id objc_getAssociatedObject(id object, const void *key);
#endif
