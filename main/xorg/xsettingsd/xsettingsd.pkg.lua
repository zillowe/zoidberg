local version = ZOI.VERSION or "1.0.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Codeberg's archive of the release tag; matches Fedora's sources file
-- (SHA512). Upstream publishes no signature.
local sha512 =
	"b5f82e1276c6f39a790441a0b75fcb725bb7e65020fc6ef512688510b87570fd447a3e4fa814fbf0d4b1097854cc3f2f9111a9f0752b75b6e4b1752a8ca90e65"

-- As Arch Linux and Fedora build it (CMake, XFixes so that Xwayland can exit
-- when only xsettingsd is left, the systemd user unit): the XSETTINGS daemon
-- through which KDE's kde-gtk-config hands GTK settings to X11 GTK
-- applications under Xwayland. Upstream's GoogleTest tests run.

metadata({
	name = "xsettingsd",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Provides settings to X11 applications via the XSETTINGS specification",
	website = "https://codeberg.org/derat/xsettingsd",
	git = "https://codeberg.org/derat/xsettingsd",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniel Erat",
		website = "https://codeberg.org/derat/xsettingsd",
	},
	bins = { "dump_xsettings", "xsettingsd" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xsettingsd" },
		hints = { dnf = "xsettingsd", pacman = "xsettingsd" },
	},
	tags = { "c++", "x11", "xsettings", "daemon" },
	sources = {
		{
			url = "https://codeberg.org/derat/xsettingsd/archive/v" .. version .. ".tar.gz",
			name = "xsettingsd-" .. version .. ".tar.gz",
			sha512 = sha512,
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
					-- upstream's tests
					"zoi:@core/gtest",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxfixes:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxfixes",
		},
	},
})

-- Codeberg's archive unpacks to xsettingsd/, without the version.
local src = "xsettingsd"

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=ON" })
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Fedora's %check), then the staged files.
	sh.run([[
		ctest --test-dir build --output-on-failure
		test -x "$ROOT/usr/bin/xsettingsd"
		test -x "$ROOT/usr/bin/dump_xsettings"
		grep -q '^ExecStart=/usr/bin/xsettingsd' "$ROOT/usr/lib/systemd/user/xsettingsd.service"
		readelf -d "$ROOT/usr/bin/xsettingsd" | grep -q 'libXfixes'
		ls "$ROOT"/usr/share/man/man1/xsettingsd.1* >/dev/null
	]])
	return true
end
