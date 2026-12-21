local version = ZOI.VERSION or "2.1.13"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"5c7a1b9f48087258f49653ecb4ce24d7015a9ef4015ad6ffa910a101d5bd37c657c26fc948eaae30c4abeb54d1cda33290878161bd73bb50e4e85f7dc667c36d"
-- Release signing key (Nick Mathewson), one of those Arch Linux lists. The
-- hash matches Gentoo's Manifest (sha512) and Arch's PKGBUILD (sha256).
local signing_key = "2133BC600AB133E1D826D173FE43009C4607B1FB"

-- As Arch Linux builds libevent, with its regression tests as Arch runs
-- them. The Doxygen reference (Arch's separate libevent-docs) is not
-- packaged.

metadata({
	name = "libevent",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Event notification library",
	website = "https://libevent.org/",
	git = "https://github.com/libevent/libevent",
	license = "BSD-3-Clause-Modification",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Niels Provos, Nick Mathewson and the libevent contributors",
		website = "https://libevent.org/",
	},
	bins = { "event_rpcgen.py" },
	provides = {
		"libevent-2.1.so",
		"libevent_core-2.1.so",
		"libevent_extra-2.1.so",
		"libevent_openssl-2.1.so",
		"libevent_pthreads-2.1.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = {
			"libevent-2.1.so.7",
			"libevent_core-2.1.so.7",
			"libevent_extra-2.1.so.7",
			"libevent_openssl-2.1.so.7",
			"libevent_pthreads-2.1.so.7",
		},
		hints = { dnf = "libevent", pacman = "libevent" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "event-loop", "networking" },
	sources = {
		{
			url = "https://github.com/libevent/libevent/releases/download/release-" .. version .. "-stable/libevent-" .. version .. "-stable.tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/openssl",
		},
		optional = {
			"zoi:@core/python: event_rpcgen.py",
		},
	},
})

local src = "libevent-" .. version .. "-stable"

function prepare()
	-- Upstream commit f5ad737, which Arch Linux applies: the CMake build
	-- defines EVENT__SIZEOF_TIME_T in event-config.h, as autotools does
	-- (needed by programs such as Thunderbird built against it).
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-EVENT__SIZEOF_TIME_T.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Arch Linux's options, without the Doxygen reference.
	cmake.configure(src, "build", {
		"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
		"-DCMAKE_SKIP_INSTALL_RPATH=TRUE",
		"-DEVENT__DISABLE_REGRESS=OFF",
		"-DEVENT__DOXYGEN=OFF",
		"-DEVENT__LIBRARY_TYPE=SHARED",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	sh.run([[rm -rf "$ROOT/usr/share/doc"]])
	zlicense(src .. "/LICENSE")
end

-- The regression tests Arch Linux leaves out as flaky (timer and change
-- list tests of the epoll, select and poll back ends; libevent issue
-- 1407).
local flaky_tests = {
	"regress__timerfd_EPOLL",
	"regress__timerfd_EPOLL_debug",
	"regress__changelist_EPOLL",
	"regress__changelist_EPOLL_debug",
	"regress__timerfd_changelist_EPOLL",
	"regress__timerfd_changelist_EPOLL_debug",
	"regress__SELECT",
	"regress__SELECT_debug",
	"regress__POLL",
	"regress__POLL_debug",
	-- Measures the rate reached, which a busy CI runner misses.
	"test-ratelim__group_lim",
}

function test()
	-- Upstream's regression tests (over loopback), as Arch Linux runs
	-- them; then the staged libraries.
	cmake.test("build", { "--stop-on-failure", "--exclude-regex", "(" .. table.concat(flaky_tests, "|") .. ")" })
	sh.run([[
		for lib in libevent libevent_core libevent_extra libevent_openssl libevent_pthreads; do
			test -e "$ROOT/usr/lib/$lib-2.1.so.7"
			test -e "$ROOT/usr/lib/$lib.so"
		done
		grep -q 'EVENT__SIZEOF_TIME_T' "$ROOT/usr/include/event2/event-config.h"
	]])
	return true
end
