-- Version: always @main/pipewire's. The codec is a plugin of PipeWire's
-- Bluetooth module and uses its internal codec interface, so it must come
-- from the same release: update this recipe (version and hash) together
-- with @main/pipewire.
local version = ZOI.VERSION or "1.6.12"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The same archive and hash as @main/pipewire: GitLab's archive of the
-- 1.6.12 tag; the hash matches Gentoo's Manifest. Upstream signs nothing.
local sha512 =
	"c8596bbc7654803ff9fcde73cc0094ff58420b82ddd6760f8ce7571441edfabb4e233b703dd8d2f61205cc83caddc697051520d5894cecda08b9870344fb7cc0"

-- PipeWire's Bluetooth AAC codec (libspa-codec-bluez5-aac.so) and nothing
-- else: the part of Arch Linux's pipewire-audio that links
-- @extra/libfdk-aac, whose licence keeps it out of main. @main/pipewire is
-- built without it; its Bluetooth module (pipewire:audio) loads every codec
-- plugin found in /usr/lib/spa-0.2/bluez5, so installing this package adds
-- AAC to A2DP. The rest of PipeWire is configured only as far as the codec
-- needs (the Bluetooth plugin's dependencies), and only the codec is built.

metadata({
	name = "pipewire-aac",
	repo = "extra",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "AAC Bluetooth (A2DP) codec for PipeWire, using Fraunhofer FDK AAC",
	website = "https://pipewire.org/",
	git = "https://gitlab.freedesktop.org/pipewire/pipewire",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Wim Taymans and the PipeWire contributors",
		website = "https://pipewire.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = {
		"c",
		"audio",
		"bluetooth",
		"codec",
		"aac",
		"plugin",
	},
	sources = {
		{
			-- GitLab there may send the archive with another compression, which
			-- fails the hash; Gentoo keeps the original.
			url = {
				"https://gitlab.freedesktop.org/pipewire/pipewire/-/archive/"
					.. version
					.. "/pipewire-"
					.. version
					.. ".tar.bz2",
				"https://distfiles.gentoo.org/distfiles/62/pipewire-" .. version .. ".tar.bz2",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bluez:dev",
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@extra/libfdk-aac:dev",
					"zoi:@main/sbc:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@extra/libfdk-aac",
			-- the Bluetooth module that loads the codec
			"zoi:@main/pipewire:audio",
		},
	},
})

local src = "pipewire-" .. version
local plugin = "spa/plugins/bluez5/libspa-codec-bluez5-aac.so"

function build()
	once.run("built", function()
		-- Everything that is not needed for the Bluetooth plugin is off;
		-- the options that default to enabled are turned off by name.
		meson.setup(src, "build", {
			"--auto-features=disabled",
			"-Dspa-plugins=enabled",
			"-Ddbus=enabled",
			"-Dbluez5=enabled",
			"-Dbluez5-codec-aac=enabled",
			"-Ddocs=disabled",
			"-Dman=disabled",
			"-Dexamples=disabled",
			"-Dtests=disabled",
			"-Dpipewire-jack=disabled",
			"-Dpipewire-v4l2=disabled",
			"-Dflatpak=disabled",
			"-Dsession-managers=[]",
		})
		sh.run([[meson compile -C build spa-codec-bluez5-aac]])
	end)
end

function package()
	sh.run([[install -Dm755 "build/$PLUGIN" -t "$ROOT/usr/lib/spa-0.2/bluez5"]], { PLUGIN = plugin })
	zlicense(src .. "/COPYING")
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged codec is a SPA plugin (its factory entry point, under the
	-- name the Bluetooth module looks up) that links FDK AAC, and the only
	-- file staged (besides the licence).
	sh.run([[
		so="$ROOT/usr/lib/spa-0.2/bluez5/libspa-codec-bluez5-aac.so"
		nm -D --defined-only "$so" | grep -q ' spa_handle_factory_enum$'
		strings "$so" | grep -q 'api.codec.bluez5.media.aac'
		readelf -d "$so" | grep -q 'NEEDED.*\[libfdk-aac\.so\.2\]'
		test "$(find "$ROOT/usr/lib" -type f | wc -l)" -eq 1
	]])
	return true
end
