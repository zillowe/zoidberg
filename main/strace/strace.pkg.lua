local version = ZOI.VERSION or "7.3"
local sha512 = "177f6de73ba731cba4e71ea8407e663d8f96a4bd59b6aeba4db9b57c55b438d4b764b5f694ec4011e867ba70c55f75cecf6747b0afd0311aa4f23fc51a5351f6"
-- Upstream's release tarball, pinned by the sha512 Fedora's `sources`
-- publishes for it, and checked against its signature with the key Arch
-- Linux lists (Dmitry V. Levin; the same key core/pam checks with).
local signing_key = "7BECFE3AF7B280BB52FF77F104BA4521C996DDE1"

-- strace, built as Arch Linux builds it: stack traces (-k) through the
-- system libunwind, and the personality support for 32-bit programs
-- (mpers) where the compiler can build it. Upstream's test suite runs in
-- test(), as Arch's check().

metadata({
	name = "strace",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Diagnostic, debugging and instructional system call tracer",
	website = "https://strace.io/",
	git = "https://github.com/strace/strace",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The strace developers",
		website = "https://strace.io/",
	},
	bins = { "strace", "strace-log-merge" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "strace" },
		hints = { dnf = "strace", pacman = "strace", apt = "strace" },
	},
	tags = { "c", "cli", "debugging", "tracing", "syscalls" },
	sources = {
		{
			url = "https://strace.io/files/" .. version .. "/strace-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
	ci = { tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" }, timeout = "5h" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libunwind",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libunwind",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "strace-$VER"
		./configure --prefix=/usr --with-libunwind --enable-mpers=check
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "strace-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)
	zdoc("strace-" .. version .. "/NEWS")
	zlicense("strace-" .. version .. "/COPYING")
end

function test()
	-- Upstream's test suite (Arch Linux's check()), then the staged strace
	-- traces a program's system calls, counts them, and prints a stack
	-- trace through libunwind.
	cmd(
		[=[
		cd "strace-$VER"
		if [ "$(id -u)" = 0 ]; then
			# These four fail in the build container, where root gets past
			# the point at which they stop or skip for a user.
			for t in attach-p-eperm-yama.test bpf-obj_get_info_by_fd-link.gen.test \
				fspick.gen.test fspick-P.gen.test; do
				test -f "tests/$t"
				printf '#!/bin/sh\nexit 77\n' > "tests/$t"
			done
		fi
		make -j"$(nproc)" check || { cat tests*/test-suite.log; exit 1; }
		cd ..

		S="$ROOT/usr/bin/strace"
		"$S" -V | grep -qF "version $VER"
		"$S" -V | grep -q 'stack-trace=libunwind'
		test -s "$ROOT/usr/share/man/man1/strace.1"
		w="$(mktemp -d "$PWD/strace-test.XXXXXX")"
		printf 'zoidberg\n' > "$w/file"
		"$S" -f -e trace=openat -o "$w/log" cat "$w/file" >/dev/null
		grep -qF "$w/file" "$w/log"
		"$S" -c -o "$w/count" true
		grep -q 'total' "$w/count"
		"$S" -k -e trace=exit_group -o "$w/stack" true
		grep -q '>' "$w/stack"
		readelf -d "$S" | grep -q libunwind
		rm -rf "$w"
	]=],
		opts
	)
	return true
end
