// Ends this process when the one that started it is gone.
//
// After a crash or a force quit nobody tells perl to stop. It would notice the closed pipe only
// when it has a line to write, and while nothing plays that moment may never come.

#import <dispatch/dispatch.h>
#import <stdlib.h>
#import <unistd.h>

static dispatch_source_t parentWatch;

__attribute__((constructor)) static void watchParent(void) {
    // Without the variable the adapter behaves as upstream made it, for example in a shell
    if (getenv("LIVENOTCH_WATCH_PARENT") == NULL) {
        return;
    }
    pid_t parent = getppid();
    if (parent <= 1) {
        _exit(0);
    }
    parentWatch = dispatch_source_create(DISPATCH_SOURCE_TYPE_PROC, (uintptr_t)parent, DISPATCH_PROC_EXIT,
                                         dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
    dispatch_source_set_event_handler(parentWatch, ^{
        _exit(0);
    });
    // The parent may have died before the kernel started to watch it
    dispatch_source_set_registration_handler(parentWatch, ^{
        if (getppid() != parent) {
            _exit(0);
        }
    });
    dispatch_resume(parentWatch);
}
