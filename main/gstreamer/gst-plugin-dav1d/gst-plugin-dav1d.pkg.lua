local version = ZOI.VERSION or "0.15.4"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the 0.15.4 tag of gst-plugins-rs; the hash matches
-- Alpine Linux's APKBUILD (sha512). (Arch Linux builds the tag, signed by
-- Sebastian Dröge, from git; the archive is not signed.)
local sha512 =
	"e1c072f74bcb14d20a9356d8cb5d2e11f29baf7b06863514d0f0b51ce27e94bc24aa6149deeae611149faa35761c6cbd2f5f938d67bc6c0438b67ca9b9d207f1"

-- GStreamer's dav1d AV1 decoder (dav1ddec), the gst-plugin-dav1d package
-- Arch Linux builds from its gst-plugins-rs pkgbase (Fedora ships it as
-- gstreamer1-plugin-dav1d). gst-plugins-bad no longer has a dav1d
-- decoder; this is GStreamer's software AV1 decoder on core/dav1d, ranked
-- above the aom one. Only this plugin's crate is built here (cargo-c, as
-- @main/gstreamer/gst-plugin-gtk4 builds its own), with Arch's patch that
-- moves the gtk-rs crates from git branches to crates.io releases
-- (patches/; the workspace's lockfile is shared). The crates are fetched
-- in prepare() with the lockfile pinning each by its checksum (cargo
-- fetch --locked), and the build is offline.

metadata({
	name = "gst-plugin-dav1d",
	repo = "main/gstreamer",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GStreamer dav1d AV1 decoder plugin",
	website = "https://gitlab.freedesktop.org/gstreamer/gst-plugins-rs",
	git = "https://gitlab.freedesktop.org/gstreamer/gst-plugins-rs",
	license = "MIT OR Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Philippe Normand, Sebastian Dröge and the gst-plugins-rs contributors",
		website = "https://gitlab.freedesktop.org/gstreamer/gst-plugins-rs",
	},
	replaces = { "@main/gst-plugin-dav1d<=0.15.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/lib/gstreamer-1.0/libgstdav1d.so" },
		hints = { dnf = "gstreamer1-plugin-dav1d", pacman = "gst-plugin-dav1d", apt = "gstreamer1.0-plugins-rs" },
	},
	tags = { "rust", "gstreamer", "plugin", "video", "av1", "decoder" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/gstreamer/gst-plugins-rs/-/archive/"
				.. version
				.. "/gst-plugins-rs-"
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
					"zoi:@core/cargo-c",
					"zoi:@core/dav1d:dev",
					"zoi:@core/gcc",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/dav1d",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@main/gstreamer/gst-plugins-base:libs",
			"zoi:@main/gstreamer",
		},
	},
	test = {
		required = {
			-- gst-launch-1.0 and gst-inspect-1.0
			"zoi:@main/gstreamer",
			-- the AV1 test stream (av1enc, av1parse)
			"zoi:@main/gstreamer/gst-plugins-bad",
		},
	},
})

local src = "gst-plugins-rs-" .. version
local cargo_c_options = table.concat({
	"--prefix /usr",
	"--libdir /usr/lib",
	"--library-type cdylib",
	"--package gst-plugin-dav1d",
}, " ")
-- Arch Linux's Cargo profile.
local env = [[
	export CARGO_HOME="$PWD/cargo-home"
	export CARGO_PROFILE_RELEASE_LTO=true CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1
]]

function prepare()
	once.run("prepared", function()
		sh.run(
			env
				.. [[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-Update-lockfile.patch"
			cd "$SRC"
			cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(env .. [[cd "$SRC" && cargo cbuild --release --frozen ]] .. cargo_c_options, { SRC = src })
	end)
end

function package()
	sh.run(env .. [[cd "$SRC" && cargo cinstall --release --frozen --destdir "$ROOT" ]] .. cargo_c_options, {
		SRC = src,
	})
	-- The pkg-config file is for static linking of the plugin, which
	-- Arch Linux ships too; kept with the plugin.
	files.keep({ "usr/lib/gstreamer-1.0/libgstdav1d.so", "usr/lib/pkgconfig/gstdav1d.pc" })
	zlicense(src .. "/video/dav1d/LICENSE-MIT")
	zlicense(src .. "/video/dav1d/LICENSE-APACHE")
end

function test()
	-- GStreamer loads the staged plugin, and dav1ddec decodes a short AV1
	-- stream from the aom encoder.
	sh.run([[
		export GST_PLUGIN_PATH_1_0="$ROOT/usr/lib/gstreamer-1.0"
		export GST_REGISTRY_1_0="$PWD/gst-registry.bin"
		readelf -d "$ROOT/usr/lib/gstreamer-1.0/libgstdav1d.so" | grep -q 'NEEDED.*\[libdav1d\.so'
		gst-inspect-1.0 dav1ddec | grep -q 'Dav1d AV1 Decoder'
		gst-inspect-1.0 dav1d | grep -q "$VER"
		gst-launch-1.0 -q videotestsrc num-buffers=5 ! video/x-raw,width=64,height=64 \
			! av1enc cpu-used=8 ! av1parse ! dav1ddec ! fakesink
	]], { VER = version })
	return true
end
