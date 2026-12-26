/* SPDX-License-Identifier: Apache-2.0 */
/*
 * The first program of the test virtual machine: loads the live patch the
 * kernel command line names (livepatch=NAME, in /livepatch.ko.zst), waits
 * until every task uses it, turns it off, removes it and powers off. Built
 * with the kernel's nolibc, so the machine needs nothing else.
 */
#include <linux/module.h>

#define KLP "/sys/kernel/livepatch/"

/* Prints a line in one write, so kernel messages do not split it. */
static void say(const char *what, const char *detail)
{
	char line[256];
	int len = snprintf(line, sizeof(line), "\n%s %s\n", what, detail);

	write(1, line, len);
}

/* Prints what failed, and ends the test without its success line. */
static void fail(const char *what)
{
	char detail[192];

	snprintf(detail, sizeof(detail), "%s: errno %d", what, errno);
	say("LIVEPATCH-FAILED", detail);
	reboot(LINUX_REBOOT_CMD_POWER_OFF);
	for (;;)
		sleep(1);
}

/* The first character of the live patch's sysfs file, or 0 without it. */
static char state(const char *name, const char *file)
{
	char path[256], value = 0;
	int fd;

	snprintf(path, sizeof(path), KLP "%s/%s", name, file);
	fd = open(path, O_RDONLY);
	if (fd < 0)
		return 0;
	if (read(fd, &value, 1) != 1)
		value = 0;
	close(fd);
	return value;
}

int main(void)
{
	const char *name = getenv("livepatch");
	char path[256];
	int fd, i;

	mkdir("/proc", 0755);
	mkdir("/sys", 0755);
	if (mount("proc", "/proc", "proc", 0, 0) || mount("sysfs", "/sys", "sysfs", 0, 0))
		fail("mount");
	if (!name)
		fail("no livepatch= on the command line");

	fd = open("/livepatch.ko.zst", O_RDONLY);
	if (fd < 0)
		fail("open");
	/* lockdown=integrity: only accepted with a signature the kernel trusts. */
	if (syscall(__NR_finit_module, fd, "", MODULE_INIT_COMPRESSED_FILE))
		fail("finit_module");
	close(fd);
	for (i = 0; state(name, "transition") != '0'; i++) {
		if (i == 60)
			fail("the transition did not finish");
		sleep(1);
	}
	if (state(name, "enabled") != '1')
		fail("not enabled");
	say("LIVEPATCH-LOADED", name);

	snprintf(path, sizeof(path), KLP "%s/enabled", name);
	fd = open(path, O_WRONLY);
	if (fd < 0 || write(fd, "0", 1) != 1)
		fail("disable");
	close(fd);
	for (i = 0; state(name, "enabled"); i++) {
		if (i == 60)
			fail("it was not turned off");
		sleep(1);
	}
	if (syscall(__NR_delete_module, name, O_NONBLOCK))
		fail("delete_module");
	say("LIVEPATCH-REMOVED", name);
	reboot(LINUX_REBOOT_CMD_POWER_OFF);
	return 0;
}
