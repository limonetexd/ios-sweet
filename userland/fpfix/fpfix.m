/*
 * fpfix.dylib: lets fileproviderd keep its FP library on an HFS+ /private/var (Files "On My iPhone").
 *
 * Ported from phone/tools/fpfix.m in Yofuness/ios-sunfish,
 * commit bf1e900497b62efd17000a32eeb495f4832b7109 (MIT, licence below).
 * Changes here: stderr copy of each message, argument count check, unused-parameter annotations.
 *
 * Loaded with DYLD_INSERT_LIBRARIES. In fileproviderd only (getprogname), two FileProviderDaemon
 * methods are replaced:
 *   -[FPDVolume isEligibleForFPFS:]      -> YES (was: NO unless f_fstypename is "apfs")
 *   -[FPDVolume resolveRoleForVolume:]   -> 3   (what APFS role 0 gives; HFS failed _APFSVolumeRole -> 0)
 * A missing class or selector is a no-op. Off: FPFIX_OFF=1 in the job's environment.
 *
 * MIT License
 *
 * Copyright (c) 2026 dipa-studio
 *
 * Permission is hereby granted, free of charge, to any person obtaining a copy
 * of this software and associated documentation files (the "Software"), to deal
 * in the Software without restriction, including without limitation the rights
 * to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
 * copies of the Software, and to permit persons to whom the Software is
 * furnished to do so, subject to the following conditions:
 *
 * The above copyright notice and this permission notice shall be included in all
 * copies or substantial portions of the Software.
 *
 * THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
 * IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
 * FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
 * AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
 * LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
 * OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
 * SOFTWARE.
 */
#import <Foundation/Foundation.h>
#include <mach-o/dyld.h>
#include <objc/runtime.h>
#include <os/log.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static BOOL fpfix_eligible(__unused id self, __unused SEL _cmd, __unused void *volinfo)
{
	return YES;
}

static int fpfix_role(__unused id self, __unused SEL _cmd, __unused void *volinfo)
{
	return 3;
}

static int fpfix_done;

static void fpfix_swizzle(Class c, const char *name, IMP imp)
{
	SEL sel = sel_registerName(name);
	Method m = class_getInstanceMethod(c, sel);
	if (!m || ![c instancesRespondToSelector:sel]) {
		os_log(OS_LOG_DEFAULT, "fpfix: -[FPDVolume %{public}s] missing, skipped", name);
		fprintf(stderr, "fpfix: -[FPDVolume %s] missing, skipped\n", name);
		return;
	}
	unsigned int nargs = method_getNumberOfArguments(m);
	if (nargs != 3) {
		os_log(OS_LOG_DEFAULT, "fpfix: -[FPDVolume %{public}s] has %u arguments, not 3, skipped", name, nargs);
		fprintf(stderr, "fpfix: -[FPDVolume %s] has %u arguments, not 3, skipped\n", name, nargs);
		return;
	}
	method_setImplementation(m, imp);
	os_log(OS_LOG_DEFAULT, "fpfix: -[FPDVolume %{public}s] replaced", name);
	fprintf(stderr, "fpfix: -[FPDVolume %s] replaced\n", name);
}

/* FileProviderDaemon may be initialized after us: retry on every image load until the class exists */
static void fpfix_try(__unused const struct mach_header *mh, __unused intptr_t slide)
{
	if (fpfix_done)
		return;
	Class c = objc_getClass("FPDVolume");
	if (!c)
		return;
	fpfix_done = 1;
	fpfix_swizzle(c, "isEligibleForFPFS:", (IMP)fpfix_eligible);
	fpfix_swizzle(c, "resolveRoleForVolume:", (IMP)fpfix_role);
}

__attribute__((constructor)) static void fpfix_init(void)
{
	if (strcmp(getprogname(), "fileproviderd") != 0)
		return;
	if (getenv("FPFIX_OFF")) {
		os_log(OS_LOG_DEFAULT, "fpfix: FPFIX_OFF set, not patching");
		fprintf(stderr, "fpfix: FPFIX_OFF set, not patching\n");
		return;
	}
	_dyld_register_func_for_add_image(fpfix_try);	/* also called for every image already loaded */
}
