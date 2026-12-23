/*
 * excprobe: say why a system service dies of an uncaught NSException.
 *
 * Inserted into mediaserverd by its launchd job (tools/root-hardware.py). CoreFoundation gives the reason to
 * os_log only, which this root cannot read; here it goes to stderr, which the kernel keeps for the names in
 * boot-arg sweetoslog, as "|mediaserverd| ...". The addresses are of the throw, not of the abort.
 * It only prints: the handler that was there before runs afterwards and the program ends as it would have.
 */
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <string.h>
#include <unistd.h>

static NSUncaughtExceptionHandler *before;

static void
line(NSString *text)
{
	const char *s = [text stringByAppendingString:@"\n"].UTF8String;	/* one write a line: they stay whole in the log */
	if (s != NULL)
		(void)write(STDERR_FILENO, s, strlen(s));
}

static void
died(NSException *e)
{
	@autoreleasepool {
		line([NSString stringWithFormat:@"EXC %@: %@", e.name, e.reason]);
		for (NSNumber *n in e.callStackReturnAddresses) {
			Dl_info at;
			const void *pc = (const void *)n.unsignedLongValue;
			if (dladdr(pc, &at) && at.dli_fname != NULL)
				line([NSString stringWithFormat:@"EXC  %p %s %s+%ld", pc, strrchr(at.dli_fname, '/') + 1,
				    at.dli_sname ?: "?", (long)((const char *)pc - (const char *)(at.dli_saddr ?: at.dli_fbase))]);
			else
				line([NSString stringWithFormat:@"EXC  %p", pc]);
		}
	}
	if (before != NULL)
		before(e);
}

__attribute__((constructor)) static void
start(void)
{
	before = NSGetUncaughtExceptionHandler();
	NSSetUncaughtExceptionHandler(died);
	line(@"EXC probe ready");
}
