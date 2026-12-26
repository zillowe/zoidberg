local version = ZOI.VERSION or "0.15.4"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the 0.15.4 tag of gst-plugins-rs; the hash matches
-- Alpine Linux's APKBUILD (sha512). (Arch Linux builds the tag, signed by
-- Sebastian Dröge, from git; the archive is not signed.)
local sha512 =
	"e1c072f74bcb14d20a9356d8cb5d2e11f29baf7b06863514d0f0b51ce27e94bc24aa6149deeae611149faa35761c6cbd2f5f938d67bc6c0438b67ca9b9d207f1"

-- GStreamer's GTK 4 video sink (gtk4paintablesink: GNOME's Showtime, Snapshot,
-- Camera and other GTK 4 players), the gst-plugin-gtk4 package Arch Linux
-- builds from its gst-plugins-rs pkgbase. Only this plugin's crate is built
-- here (cargo-c, with Arch's features for it: GTK 4.20 API, DMA-BUF
-- import, Wayland EGL, X11 EGL and GLX, GStreamer 1.28), with Arch's patch
-- that moves the gtk-rs crates from git branches to crates.io releases
-- (patches/). The rest of gst-plugins-rs is not packaged yet.
-- The crates are fetched in prepare() with the lockfile pinning each by
-- its checksum (cargo fetch --locked), and the build is offline.

metadata({
	name = "gst-plugin-gtk4",
	repo = "main/gstreamer",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GStreamer GTK 4 video sink",
	website = "https://gitlab.freedesktop.org/gstreamer/gst-plugins-rs",
	git = "https://gitlab.freedesktop.org/gstreamer/gst-plugins-rs",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Bilal Elmoussaoui, Jordan Petridis, Sebastian Dröge and the gst-plugins-rs contributors",
		website = "https://gitlab.freedesktop.org/gstreamer/gst-plugins-rs",
	},
	replaces = { "@main/gnome/gst-plugin-gtk4<=0.15.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/lib/gstreamer-1.0/libgstgtk4.so" },
		hints = { dnf = "gstreamer1-plugin-gtk4", pacman = "gst-plugin-gtk4", apt = "gstreamer1.0-gtk4" },
	},
	tags = { "rust", "gstreamer", "plugin", "video", "gtk", "gnome" },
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
					"zoi:@core/gcc",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gstreamer/gst-plugins-bad:dev",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@main/cairo",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/graphene",
			"zoi:@main/gstreamer/gst-plugins-base:libs",
			"zoi:@main/gstreamer",
			"zoi:@main/pango",
		},
	},
	test = {
		required = {
			-- gst-inspect-1.0.
			"zoi:@main/gstreamer",
		},
	},
})

local src = "gst-plugins-rs-" .. version
local cargo_c_options = table.concat({
	"--prefix /usr",
	"--libdir /usr/lib",
	"--library-type cdylib",
	"--package gst-plugin-gtk4",
	"--features gtk_v4_20,dmabuf,waylandegl,x11egl,x11glx,v1_28",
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
	files.keep({ "usr/lib/gstreamer-1.0/libgstgtk4.so", "usr/lib/pkgconfig/gstgtk4.pc" })
	zlicense(src .. "/LICENSE-MPL-2.0")
end

function test()
	-- GStreamer loads the staged plugin and lists its sink.
	sh.run([[
		export GST_PLUGIN_SYSTEM_PATH_1_0= GST_PLUGIN_PATH_1_0="$ROOT/usr/lib/gstreamer-1.0"
		export GST_REGISTRY_1_0="$PWD/gst-registry.bin"
		gst-inspect-1.0 gtk4paintablesink | grep -q 'GTK 4 Paintable Sink'
		gst-inspect-1.0 gtk4 | grep -q "$VER"
	]], { VER = version })
	return true
end
