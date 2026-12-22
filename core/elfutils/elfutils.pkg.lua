local version = ZOI.VERSION or "0.197"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"66287a189cf939216e87781e3376908f5ac7ae0c1ba9f20424bbcf1696257475de736b01727ca3d1eba5c57197e141c6e46633546dd3aac30b7faed9b40f0782"
-- Release signing key (Aaron Merey), matching Arch Linux's validpgpkeys.
local signing_key = "6C2B631563B8D330578D3CB474FD3FA2779E7073"

-- As Arch Linux builds it and splits it (elfutils, libelf, debuginfod),
-- with upstream's test suite as Arch runs it: without three tests that
-- fail on binaries with binutils 2.45+'s PT_GNU_SFRAME segment
-- (https://sourceware.org/bugzilla/show_bug.cgi?id=34459). Rocky Linux's
-- one patch (for big-endian hosts) does not apply here.

metadata({
	name = "elfutils",
	repo = "core",
	version = version,
	revision = "6",
	debug = { sub_package = true },
	description = "Handle ELF object files and DWARF debugging information",
	website = "https://sourceware.org/elfutils/",
	license = "GPL-3.0-or-later AND (GPL-2.0-or-later OR LGPL-3.0-or-later)",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The elfutils developers",
		website = "https://sourceware.org/elfutils/",
	},
	bins = {
		"eu-addr2line",
		"eu-ar",
		"eu-elfclassify",
		"eu-elfcmp",
		"eu-elfcompress",
		"eu-elflint",
		"eu-findtextrel",
		"eu-make-debug-archive",
		"eu-nm",
		"eu-objdump",
		"eu-ranlib",
		"eu-readelf",
		"eu-size",
		"eu-srcfiles",
		"eu-stack",
		"eu-stackprof",
		"eu-strings",
		"eu-strip",
		"eu-unstrip",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		libelf = {},
		debuginfod = { "debuginfod", "debuginfod-find" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "eu-ar" },
			hints = { dnf = "elfutils", pacman = "elfutils" },
		},
		libelf = {
			libs = { "libasm.so.1", "libdebuginfod.so.1", "libdw.so.1", "libelf.so.1" },
			hints = { dnf = "elfutils-libs elfutils-debuginfod-client elfutils-libelf" },
		},
		debuginfod = {
			commands = { "debuginfod" },
			hints = { dnf = "elfutils-debuginfod" },
		},
	},
	sub_packages = { "main", "libelf", "debuginfod" },
	main_subs = { "main" },
	tags = { "c", "library", "cli", "elf", "debug" },
	sources = {
		{
			url = {
				"https://mirrors.kernel.org/sourceware/elfutils/" .. version .. "/elfutils-" .. version .. ".tar.bz2",
				"https://sourceware.org/pub/elfutils/" .. version .. "/elfutils-" .. version .. ".tar.bz2",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- the test list is edited, so the build system is
					-- regenerated
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/bison",
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/json-c",
					"zoi:@core/libarchive",
					"zoi:@core/libmicrohttpd",
					"zoi:@core/m4",
					"zoi:@core/make",
					"zoi:@core/sqlite",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/json-c",
					"zoi:@core/libarchive",
				},
			},
			libelf = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/glibc",
					"zoi:@core/json-c",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
			debuginfod = {
				required = {
					"zoi:@core/elfutils:libelf",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/json-c",
					"zoi:@core/libarchive",
					"zoi:@core/libmicrohttpd",
					"zoi:@core/sqlite",
					"zoi:@core/xz",
				},
			},
		},
	},
})

local src = "elfutils-" .. version

function prepare()
	-- Tests Arch Linux leaves out, and the two that profile every process
	-- of the machine, which find no programs they can read on a CI host.
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			sed -e 's/run-strip-strmerge.sh//g' \
				-e 's/run-elflint-self.sh//g' \
				-e 's/run-reverse-sections-self.sh//g' \
				-e 's/run-stackprof-system-gprof.sh//g' \
				-e 's/run-stackprof-system.sh//g' \
				-i tests/Makefile.am
			autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- debuginfod as Arch: the client library (libdebuginfod, curl + json-c)
	-- goes to libelf, the server and debuginfod-find to the debuginfod
	-- sub-package (libmicrohttpd, sqlite, libarchive). eu-stackprof
	-- (json-c) and eu-srcfiles (libarchive) are in main.
	-- IMA signature verification is off (it needs librpm); the cache
	-- variables stop configure from linking libcrypto/librpm (only used for
	-- it) or an optional host libpfm into the binaries.
	-- fat-lto-objects is required for non-mangled .a files in libelf.
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			CFLAGS="${CFLAGS:-} -ffat-lto-objects -g" \
			./configure \
				--prefix=/usr \
				--sysconfdir=/etc \
				--program-prefix="eu-" \
				--enable-deterministic-archives \
				--enable-maintainer-mode \
				--enable-libdebuginfod \
				--enable-debuginfod \
				--disable-debuginfod-ima-verification \
				--enable-stackprof \
				--with-libarchive \
				ac_cv_lib_rpm_headerGet=no \
				ac_cv_lib_crypto_EVP_MD_CTX_new=no \
				ac_cv_lib_pfm_pfm_get_os_event_encoding=no \
				ac_cv_header_perfmon_pfmlib_perf_event_h=no
		]],
			{ SRC = src }
		)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then split as Arch: libelf gets the libraries
	-- (including libdebuginfod), headers, /etc/debuginfod and the
	-- profile.d snippets and libelf's manual pages; debuginfod gets the
	-- server, debuginfod-find, every debuginfod manual page and the fish
	-- snippet; main gets the rest.
	autotools.install(src)
	local doc = { libelf = "libelf", debuginfod = "debuginfod", main = "elfutils" }
	if sub == "libelf" then
		files.keep({
			"etc",
			"usr/include",
			"usr/lib",
			"usr/share/man/man3/elf*",
			"usr/share/man/man3/gelf*",
			"usr/share/man/man3/libelf.3",
		})
		zlicense(src .. "/COPYING-GPLV2")
		zlicense(src .. "/COPYING-LGPLV3")
	elseif sub == "debuginfod" then
		files.keep({
			"usr/bin/debuginfod*",
			"usr/share/fish/vendor_conf.d/debuginfod.fish",
			"usr/share/man/man*/debuginfod*",
		})
		zlicense(src .. "/COPYING")
	else
		files.remove({
			"etc",
			"usr/include",
			"usr/lib",
			"usr/share/man/man3/elf*",
			"usr/share/man/man3/gelf*",
			"usr/share/man/man3/libelf.3",
			"usr/bin/debuginfod*",
			"usr/share/fish/vendor_conf.d/debuginfod.fish",
			"usr/share/man/man*/debuginfod*",
		})
		zlicense(src .. "/COPYING")
	end
	sh.run(
		[[
		find "$ROOT" -type d -empty -delete
		install -Dm644 -t "$ROOT/usr/share/doc/$DOC/" \
			"$SRC/AUTHORS" "$SRC/ChangeLog" "$SRC/NEWS" "$SRC/NOTES" "$SRC/README"
	]],
		{ SRC = src, DOC = doc[sub] }
	)
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's test suite, as Arch Linux runs it; then the staged
		-- eu-readelf and eu-nm read the staged libelf.
		autotools.check(src)
		sh.run([[
			export LD_LIBRARY_PATH="$PWD/$SRC/libelf:$PWD/$SRC/libdw:$PWD/$SRC/libasm:$PWD/$SRC/debuginfod"
			b="$ROOT/usr/bin"
			lib="$PWD/$SRC/libelf/libelf.so"
			"$b/eu-readelf" -h "$lib" | grep 'DYN' >/dev/null
			"$b/eu-nm" -D "$lib" | grep -w elf_begin >/dev/null
		]], { SRC = src })
	elseif sub == "libelf" then
		sh.run([[
			test -e "$ROOT/usr/lib/libelf.so.1"
			test -e "$ROOT/usr/lib/libdw.so.1"
			test -e "$ROOT/usr/lib/libdebuginfod.so.1"
			test -f "$ROOT/usr/include/libelf.h"
			test -f "$ROOT/usr/lib/pkgconfig/libdw.pc"
		]])
	elseif sub == "debuginfod" then
		sh.run([[
			test -x "$ROOT/usr/bin/debuginfod"
			test -x "$ROOT/usr/bin/debuginfod-find"
		]])
	end
	return true
end
