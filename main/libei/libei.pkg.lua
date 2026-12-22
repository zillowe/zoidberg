local version = ZOI.VERSION or "1.6.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's sha512sums and Fedora's sources file for GitLab's
-- archive of the release tag. Arch Linux builds the signed tag from git,
-- which needs a checkout; the archive itself is not signed.
local sha512 =
	"9d7c1eb74438ac6fe031d329af922ca019406a14a0a5ef4a0ec6d743617cc9b91aeb5306be04e1afe6daf88e731ed8a38c808aa0280d683cb596a2644aec29d0"
-- munit, the unit test framework the tests build as a Meson subproject, at
-- the commit Arch Linux pins. GitHub's archive of that commit; matches
-- Alpine Linux's sha512sums.
local munit_commit = "fbbdf1467eb0d04a6ee465def2e529e4c87f2118"
local munit_sha512 =
	"26b5599fd12be627a692823ebf496fa446be7ed04a1233fb42e0667c05109b0f804f76646e289ac660fc815baf45f77ec8caf0ff2ea7fb0b4f87f0038a2b971c"

-- As Arch Linux builds it: libei (the client side of emulated input), libeis
-- (the server side, used by compositors such as KWin and Mutter, and by
-- Xwayland) and liboeffis (the XDG RemoteDesktop portal helper, over
-- systemd's sd-bus), with the Doxygen API documentation, split as Arch Linux
-- splits it:
--   main: the libraries, their headers and pkg-config files
--   docs: the API documentation in /usr/share/doc/libei/api
-- Upstream's tests run as Arch Linux runs them: the C suites, then the
-- Python suite (pytest with structlog and python-dbusmock, which meson
-- configures when it finds them, spread with pytest-xdist).

metadata({
	name = "libei",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library for Emulated Input",
	website = "https://libinput.pages.freedesktop.org/libei/",
	git = "https://gitlab.freedesktop.org/libinput/libei",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Peter Hutterer and the libei contributors",
		website = "https://libinput.pages.freedesktop.org/libei/",
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		docs = {},
	},
	sub_provides = {
		main = { "libei.so", "libeis.so", "liboeffis.so" },
		docs = {},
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
			libs = { "libei.so.1", "libeis.so.1", "liboeffis.so.1" },
			hints = { dnf = "libei", pacman = "libei" },
		},
	},
	tags = { "c", "library", "input", "wayland", "remote-desktop" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/libinput/libei/-/archive/"
				.. version
				.. "/libei-"
				.. version
				.. ".tar.bz2",
			sha512 = sha512,
		},
		{
			url = "https://github.com/nemequ/munit/archive/" .. munit_commit .. ".tar.gz",
			name = "munit-" .. munit_commit .. ".tar.gz",
			sha512 = munit_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/libxkbcommon",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- ei-scanner, which generates the protocol code
					"zoi:@core/python",
					"zoi:@core/python/attrs",
					"zoi:@core/python/jinja2",
					"zoi:@core/python/pytest",
					"zoi:@core/python/pyyaml",
					-- the Python test suite, configured when they are found
					"zoi:@main/python/python-dbusmock",
					"zoi:@main/python/structlog",
					-- sd-bus for liboeffis
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/valgrind",
					"zoi:@main/libevdev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/libxkbcommon",
					"zoi:@core/systemd:libs",
					"zoi:@main/libevdev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest-xdist",
		},
	},
})

local src = "libei-" .. version

function prepare()
	once.run("prepared", function()
		-- munit as the subproject the tests use, where Alpine Linux links
		-- it (moved, so the source bundle holds no link out of the tree).
		sh.run(
			[[
			mkdir -p "$SRC/subprojects"
			rm -rf "$SRC/subprojects/munit"
			mv "munit-$MUNIT" "$SRC/subprojects/munit"
		]],
			{ SRC = src, MUNIT = munit_commit }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddocumentation=api", "-Dtests=enabled" })
		meson.compile("build")
		sh.run([[meson compile -C build doxygen]])
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		-- munit is only for the tests.
		sh.run([[meson install -C build --destdir "$ROOT" --skip-subprojects]])
	elseif sub == "docs" then
		sh.run([[
			mkdir -p "$ROOT/usr/share/doc/libei"
			cp -a build/doc/html "$ROOT/usr/share/doc/libei/api"
		]])
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check(): the C suites, then
		-- the Python suite), then the staged libraries.
		main = [[
			w="$(mktemp -d "$PWD/libei-test.XXXXXX")"
			XDG_RUNTIME_DIR="$w" meson test -C build --print-errorlogs --no-suite python
			meson test -C build --list | grep -q python
			XDG_RUNTIME_DIR="$w" meson test -C build --print-errorlogs --suite python
			rm -rf "$w"
			for l in libei libeis liboeffis; do
				test -e "$ROOT/usr/lib/$l.so.1"
				pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" "$l-1.0"
			done
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libei-1.0)" = "$VER"
			test ! -e "$ROOT/usr/lib/libmunit.a"
		]],
		docs = [[
			test -f "$ROOT/usr/share/doc/libei/api/index.html"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
