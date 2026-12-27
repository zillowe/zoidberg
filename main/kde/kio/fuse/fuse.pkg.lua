local version = ZOI.VERSION or "5.1.1"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512)
-- and Alpine Linux's APKBUILD, and the release is checked against its
-- signature, made with the key Arch Linux lists.
local sha512 =
	"1a529f43ac96ad3e7cfa684bb056ed70089a73bf858969cb09f297967a1d3f49d25586d75c30ae5a636cf946d09d97a5c286156e79d12f5c6105a1b965e3c1e8"
-- Fabian Vogt's key, as keyserver.ubuntu.com serves it (KDE's release keyring
-- has a copy whose expiry date has passed).
local signing_keys = {
	"21EC3FD75D26B39E820BE6FBD27C2C1AF21D8BAD", -- Fabian Vogt
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"GPL-3.0-or-later",
}

-- kio-fuse, which mounts KIO locations (sftp://, smb://, ...) through FUSE
-- 3 so that non-KDE programs can open them, started on demand over D-Bus as
-- a systemd user service, as Arch Linux builds it for Qt 6.
-- Upstream's tests mount FUSE file systems, which the build sandbox cannot
-- (Alpine Linux does not run them either), so test() checks the staged
-- files.

metadata({
	name = "fuse",
	repo = "main/kde/kio",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "FUSE interface for KIO",
	website = "https://invent.kde.org/system/kio-fuse",
	git = "https://invent.kde.org/system/kio-fuse",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	replaces = { "@main/kde/kio-fuse<=5.1.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/lib/kio-fuse" },
		hints = { dnf = "kio-fuse", pacman = "kio-fuse" },
	},
	tags = { "kde", "kio", "fuse", "filesystem" },
	sources = {
		{
			url = "https://download.kde.org/stable/kio-fuse/kio-fuse-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fuse3",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/qt6/base",
		},
	},
})

local src = "kio-fuse-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=OFF",
			"-DQT_MAJOR_VERSION=6",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test()
	-- The staged files, and what the programs link.
	sh.run(
		[[
		test -x "$ROOT/usr/lib/kio-fuse"
		readelf -d "$ROOT/usr/lib/kio-fuse" | grep -q 'libfuse3'
		test -f "$ROOT/usr/lib/systemd/user/kio-fuse.service"
		test -f "$ROOT/usr/share/dbus-1/services/org.kde.KIOFuse.service"
		test -f "$ROOT/usr/lib/tmpfiles.d/kio-fuse-tmpfiles.conf"
	]],
		{ VER = version }
	)
	return true
end
