local version = ZOI.VERSION or "2.20.1"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (SHA512); Arch Linux publishes the same
-- tarball's sha256.
local sha512 =
	"137c800f57a978bf6960e1e0a6bb6e142b3fbcad9636e73ec4e15be413f98887e72c174c7ce947af47c8279cdf823d7e5a89b61c63ce302b95620a095450a32d"
-- Upstream signs the release with 3C2C43D9447D5938EF4551EBE23B7E70B467F0BF
-- (Peter Hutterer, listed by Arch Linux), but that key is bound with SHA-1
-- self-signatures, which Zoi's verifier (Sequoia's standard policy)
-- rejects; the pinned hash is the trust anchor.

-- As Arch Linux builds it: the library, the tablet database, its udev rules
-- and hwdb entries, and the tools (libwacom-show-stylus needs the Python
-- libevdev and pyudev modules, optional as in Arch). Upstream's tests,
-- pytest ones included, run.

metadata({
	name = "libwacom",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to identify Wacom tablets and their features",
	website = "https://github.com/linuxwacom/libwacom/wiki",
	git = "https://github.com/linuxwacom/libwacom",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Linux Wacom Project",
		website = "https://github.com/linuxwacom",
	},
	bins = {
		"libwacom-list-devices",
		"libwacom-list-local-devices",
		"libwacom-show-stylus",
		"libwacom-update-db",
	},
	provides = { "libwacom.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libwacom.so.9" },
		hints = { dnf = "libwacom", pacman = "libwacom" },
	},
	tags = { "c", "library", "input", "tablet", "wacom" },
	sources = {
		{
			url = "https://github.com/linuxwacom/libwacom/releases/download/libwacom-"
				.. version
				.. "/libwacom-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libgudev",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- generates the hwdb and udev rules
					"zoi:@core/python",
					"zoi:@main/libevdev",
					-- upstream's pytest tests (meson requires them with
					-- tests enabled)
					"zoi:@core/python/pytest",
					"zoi:@main/python/libevdev",
					"zoi:@main/python/pyudev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libgudev",
			"zoi:@main/libevdev",
		},
		optional = {
			"zoi:@main/python/libevdev:for libwacom-show-stylus",
			"zoi:@main/python/pyudev:for libwacom-show-stylus",
		},
	},
})

local src = "libwacom-" .. version

function build()
	meson.setup(src, "build", { "-Ddocumentation=disabled", "-Dtests=enabled" })
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged database
	-- and tools.
	sh.run(
		[[
		meson test -C build --print-errorlogs
		test -e "$ROOT/usr/lib/libwacom.so.9"
		test -f "$ROOT/usr/lib/udev/rules.d/65-libwacom.rules"
		test -f "$ROOT/usr/lib/udev/hwdb.d/65-libwacom.hwdb"
		ls "$ROOT"/usr/share/libwacom/*.tablet >/dev/null
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libwacom)" = "$VER"
		grep -l -i 'intuos' "$ROOT"/usr/share/libwacom/*.tablet >/dev/null
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/libwacom-list-devices" --help | grep -q -- '--format'
	]],
		{ VER = version }
	)
	return true
end
