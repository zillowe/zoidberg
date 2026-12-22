local version = ZOI.VERSION or "0.1"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE GitLab's tag archive; the hash matches Fedora's sources file
-- (SHA512). Upstream does not sign releases.
local sha512 =
	"d6fde0e957e62f14ef9cb0dd2af50ae10c1c1b44e36dd6391e3eb6e66c84b07fe730550581f06822f983a4d8f29de3e71de90adabaac6777a18feacb7c2bd909"

-- kxkb2locale1, the session daemon that keeps systemd-localed's keyboard
-- layout (org.freedesktop.locale1) in step with Plasma's: when KWin is set
-- to take the layout from locale1 (as a live or installer image does, so
-- the layout chosen before login applies), the keyboard settings module
-- and the layout applet still write Plasma's own configuration, and this
-- daemon passes those changes on to localed (and the other way round).
-- Built as Fedora builds it (Arch Linux does not package it). It installs
-- an XDG autostart entry, so it runs in every Plasma session where it is
-- installed: Fedora only pulls it in on its live image (with KWin on
-- Wayland and livesys-scripts). Upstream has no tests; test() checks the
-- staged files.

metadata({
	name = "kxkb2locale1",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Watches the KDE keyboard config and applies it to org.freedesktop.locale1",
	website = "https://invent.kde.org/aleasto/kxkb2locale1",
	git = "https://invent.kde.org/aleasto/kxkb2locale1",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alessandro Astone",
		website = "https://invent.kde.org/aleasto",
	},
	bins = { "kxkb2locale1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "kxkb2locale1" },
		hints = { dnf = "kxkb2locale1" },
	},
	tags = { "kde", "qt6", "plasma", "keyboard", "localed" },
	sources = {
		{
			url = "https://invent.kde.org/aleasto/kxkb2locale1/-/archive/v"
				.. version
				.. "/kxkb2locale1-v"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/ninja",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/systemd",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/qt6-base",
		},
	},
})

local src = "kxkb2locale1-v" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged program and its desktop entries, validated as Fedora's
	-- %check does.
	sh.run([[
		test -x "$ROOT/usr/bin/kxkb2locale1"
		readelf -d "$ROOT/usr/bin/kxkb2locale1" | grep -q 'libKF6ConfigCore'
		desktop-file-validate "$ROOT/usr/share/applications/kxkb2locale1.desktop"
		desktop-file-validate "$ROOT/etc/xdg/autostart/kxkb2locale1.desktop"
	]])
	return true
end
