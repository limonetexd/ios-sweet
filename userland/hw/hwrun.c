/*
 * hwrun: start a hardware daemon from launchd if its hardware is on, late, and keep its output readable.
 *
 *   hwrun BIT SECONDS LOG PROGRAM [ARG...]
 *
 * Ends at once unless boot-arg sweethw (xnu 0188) has BIT. Waits SECONDS, moves LOG to LOG.prev, runs PROGRAM and copies its output to LOG and to stdout.
 * launchd's stdout is /dev/null, and the kernel keeps what "hwrun" writes there in the persistent
 * ring that tools/sweet-boot-test.sh pulls, as "|hwrun| text" (boot-arg sweetnull, xnu 0188).
 * This root has no shell, so the "sleep 60; ... > log" of the DC28088 speaker job cannot be used.
 * Never restarts the program: one ADSP and one modem session per boot.
 */
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/sysctl.h>
#include <sys/wait.h>
#include <unistd.h>

extern char **environ;

static void
put(int fd, const char *data, size_t left)
{
	while (fd >= 0 && left > 0) {
		ssize_t n = write(fd, data, left);
		if (n < 0 && errno == EINTR) {
			continue;
		}
		if (n <= 0) {
			return;	/* a full disk must not stop the daemon */
		}
		data += n;
		left -= (size_t)n;
	}
}

static unsigned long
sweethw(void)
{
	char args[1024] = " ";
	size_t len = sizeof(args) - 2;
	if (sysctlbyname("kern.bootargs", args + 1, &len, NULL, 0) != 0) {
		return 0;
	}
	const char *hit = strstr(args, " sweethw=");
	return hit ? strtoul(hit + 9, NULL, 0) : 0;
}

int
main(int argc, char **argv)
{
	if (argc < 5) {
		fprintf(stderr, "usage: hwrun BIT SECONDS LOG PROGRAM [ARG...]\n");
		return 2;
	}
	char line[1200];
	int n;
	if ((sweethw() & strtoul(argv[1], NULL, 0)) == 0) {
		n = snprintf(line, sizeof(line), "SWEET HWRUN: %s: off, sweethw has no bit %s\n", argv[4], argv[1]);
		put(1, line, (size_t)n);
		return 0;
	}
	argv++;
	signal(SIGPIPE, SIG_IGN);
	sleep((unsigned)strtoul(argv[1], NULL, 10));

	char old[1024];
	snprintf(old, sizeof(old), "%s.prev", argv[2]);
	(void)rename(argv[2], old);
	int log = open(argv[2], O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
	int p[2];
	if (pipe(p) != 0) {
		return 1;
	}
	posix_spawn_file_actions_t fa;
	posix_spawn_file_actions_init(&fa);
	posix_spawn_file_actions_adddup2(&fa, p[1], 1);
	posix_spawn_file_actions_adddup2(&fa, p[1], 2);
	posix_spawn_file_actions_addclose(&fa, p[0]);
	posix_spawn_file_actions_addclose(&fa, p[1]);
	pid_t pid = 0;
	int rc = posix_spawn(&pid, argv[3], &fa, NULL, argv + 3, environ);
	close(p[1]);
	n = snprintf(line, sizeof(line), "SWEET HWRUN: %s: %s, pid %d\n", argv[3], rc ? strerror(rc) : "started", (int)pid);
	put(log, line, (size_t)n);
	put(1, line, (size_t)n);
	if (rc != 0) {
		return 1;
	}
	ssize_t got;
	while ((got = read(p[0], line, sizeof(line))) != 0) {
		if (got < 0) {
			if (errno == EINTR) {
				continue;
			}
			break;
		}
		put(log, line, (size_t)got);
		put(1, line, (size_t)got);
	}
	int st = 0;
	while (waitpid(pid, &st, 0) < 0 && errno == EINTR) {
	}
	n = snprintf(line, sizeof(line), "SWEET HWRUN: %s ended, status %#x\n", argv[3], st);
	put(log, line, (size_t)n);
	put(1, line, (size_t)n);
	return 0;
}
