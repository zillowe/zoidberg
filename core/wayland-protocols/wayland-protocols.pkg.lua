local version = ZOI.VERSION or "1.50"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's sha512sums (Arch Linux pins the same tarball by
-- sha256).
local sha512 =
	"12cdc1c1d45e547f4216445f8f21a58cf3979bcf291ebc0270eda716af2fa39e482eb37c88edce9768a299b8da832421ef3cac64eb3abd5b2230a5d5f488f171"
-- Upstream signs the release with A66D805F7C9329B4C5D82767CCC4F07FAC641EFF
-- (Daniel Stone, one of the keys Arch Linux lists), but the key is only bound
-- with SHA-1 self-signatures, which Zoi's verifier (Sequoia's standard policy)
-- rejects; the pinned hash is the trust anchor.

-- As Arch Linux: the XML of the Wayland protocol extensions (stable, staging
-- and unstable) in /usr/share/wayland-protocols, with its pkg-config file.
-- Upstream's tests build every protocol with wayland-scanner and a C and
-- C++ compiler.

metadata({
	name = "wayland-protocols",
	repo = "core",
	version = version,
	revision = "1",
	description = "Specifications of extended Wayland protocols",
	website = "https://wayland.freedesktop.org/",
	git = "https://gitlab.freedesktop.org/wayland/wayland-protocols",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Wayland contributors",
		website = "https://wayland.freedesktop.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "wayland", "protocol", "xml" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/wayland/wayland-protocols/-/releases/"
				.. version
				.. "/downloads/wayland-protocols-"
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
					-- the tests compile the generated code
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/wayland",
				},
			},
		},
	},
})

local src = "wayland-protocols-" .. version

function build()
	meson.setup(src, "build", {})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	sh.run(
		[[
		meson test -C build --print-errorlogs
		test -f "$ROOT/usr/share/wayland-protocols/stable/xdg-shell/xdg-shell.xml"
		test "$(pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion wayland-protocols)" = "$VER"
	]],
		{ VER = version }
	)
	return true
end
