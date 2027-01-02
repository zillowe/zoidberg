local version = ZOI.VERSION or "4.0.3"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag (commit 727d2419c1b5), hashed from a
-- download: no distribution publishes a hash of it. Upstream signs neither
-- its tags nor its releases.
local sha512 =
	"03a8b582e378f128a71d68e8514303c4d8b49c12aa3d3c141ad03f79cc407375c3f9c8fff23d76f0d53f829502b58cfdb7c0bf03a9b4f0d66eceba844c2449fc"

-- AppManager, which installs, updates and removes AppImages for one user:
-- opening an .AppImage shows a window to install it from, with a desktop
-- entry and an icon. Built as upstream's package.nix does, on the system's
-- tools: upstream's bundling would download prebuilt dwarfs and squashfuse
-- programs. The tools are looked up at run time:
--   unsquashfs, dwarfsextract        read an AppImage's name and icon
--   squashfuse, dwarfs, fusermount3  mount an AppImage for the sandbox
--   bwrap, xdg-dbus-proxy            the sandbox, off for new apps unless
--                                    the user turns it on
--   zsync-rs                         updates that download only what changed
-- Upstream's defaults are the wanted ones, and test() holds them: no
-- background check for updates, no automatic updates of apps, and no
-- submissions to AppHub. AppManager offers to install and update itself only
-- when it runs as an AppImage, so Zoi alone updates this package.
-- It has the fixes for GHSA-p6wj-57mp-96vc and GHSA-j7pm-qc49-vpcg (apps
-- started outside their sandbox).
-- Two patches of our own, for privacy:
--   0001  names of installed apps go to Flathub only when the user opens an
--         app's sandbox settings (upstream: after every install), and to
--         AppHub on updates only for apps whose sandbox is on
--   0002  an appimg:// link downloads nothing before the user agrees

metadata({
	name = "appmanager",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Install, update and remove AppImages",
	website = "https://github.com/kem-a/AppManager",
	git = "https://github.com/kem-a/AppManager",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "kem-a and the AppManager contributors",
		website = "https://github.com/kem-a/AppManager",
	},
	bins = { "app-manager" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "app-manager" },
	},
	tags = { "vala", "gtk", "appimage", "desktop", "sandbox" },
	sources = {
		{
			url = "https://github.com/kem-a/AppManager/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "AppManager-" .. version .. ".tar.gz",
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
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:dev",
					"zoi:@core/gnutls",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libseccomp",
					"zoi:@core/libsecret",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@core/wayland",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libgee:dev",
					"zoi:@main/libsoup3:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/glib2",
			"zoi:@main/desktop-file-utils",
		},
	},
	runtime = {
		required = {
			"zoi:@core/bubblewrap",
			"zoi:@core/fuse3",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/gnutls",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/json-glib",
			"zoi:@core/libseccomp",
			"zoi:@core/libsecret",
			"zoi:@core/procps-ng",
			"zoi:@core/wayland",
			"zoi:@main/dconf",
			"zoi:@main/desktop-file-utils",
			"zoi:@main/dwarfs",
			"zoi:@main/glib-networking",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/gtk4:update-icon-cache",
			"zoi:@main/gnome/libadwaita",
			"zoi:@main/gnome/libgee",
			"zoi:@main/libsoup3",
			"zoi:@main/shared-mime-info",
			"zoi:@main/squashfs-tools",
			"zoi:@main/squashfuse",
			"zoi:@main/xdg-dbus-proxy",
			"zoi:@main/zsync-rs",
		},
		optional = {
			"zoi:@core/fuse2: running AppImages made with the older runtime",
		},
	},
})

local src = "AppManager-" .. version

function prepare()
	sh.run([[
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -d "$SRC" -Np1 -i "$p"
		done
	]], { SRC = src })
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dbundle_dwarfs=false",
			"-Dbundle_squashfuse=false",
			"-Dbundle_unsquashfs=false",
			"-Dbundle_zsync=false",
			"-Dseccomp=enabled",
			"-Dwayland_security_context=enabled",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	-- glib2's hook compiles the schemas of every package into this file.
	files.remove({ "usr/share/glib-2.0/schemas/gschemas.compiled" })

	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged program without a display: its version, and that it does not
	-- know an AppImage it has not installed. Then the defaults described
	-- above, and the file types and links it opens.
	sh.run(
		[=[
		t="$(mktemp -d "$PWD/appmanager-test.XXXXXX")"
		mkdir -p "$t/home" "$t/run" "$t/schemas"
		chmod 700 "$t/run"
		glib-compile-schemas --strict --targetdir="$t/schemas" "$ROOT/usr/share/glib-2.0/schemas"
		(
			unset APPIMAGE APPDIR DBUS_SESSION_BUS_ADDRESS DISPLAY WAYLAND_DISPLAY
			unset XDG_CACHE_HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME
			export HOME="$t/home" XDG_RUNTIME_DIR="$t/run" LC_ALL=C.UTF-8
			export GSETTINGS_BACKEND=memory GSETTINGS_SCHEMA_DIR="$t/schemas"
			app="$ROOT/usr/bin/app-manager"
			"$app" --version | grep -qxF "AppManager $VER"
			echo test > "$t/unknown.AppImage"
			test "$("$app" --is-installed "$t/unknown.AppImage" || true)" = missing
			for key in auto-check-updates auto-update-apps apphub-token-enabled; do
				test "$(gsettings get com.github.AppManager "$key")" = false
			done
			# Nothing starts at login until the user asks for it.
			test ! -e "$HOME/.config/autostart"
		)
		rm -r "$t"

		readelf -d "$ROOT/usr/bin/app-manager" > needed.txt
		for l in libadwaita-1 libgtk-4 libseccomp libsecret-1 libwayland-client; do
			grep -qF "$l" needed.txt
		done
		desktop="$ROOT/usr/share/applications/com.github.AppManager.desktop"
		desktop-file-validate "$desktop"
		grep -qx 'Exec=/usr/bin/app-manager %u' "$desktop"
		for type in application/vnd.appimage x-scheme-handler/appimg; do
			grep -q "^MimeType=.*$type;" "$desktop"
		done
		test ! -e "$ROOT/etc/xdg/autostart"
		test ! -e "$ROOT/usr/share/glib-2.0/schemas/gschemas.compiled"
		# No bundled tools.
		test "$(ls "$ROOT/usr/bin")" = app-manager
	]=],
		{ VER = version }
	)
	return true
end
