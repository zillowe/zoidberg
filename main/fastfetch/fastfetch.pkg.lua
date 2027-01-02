local version = ZOI.VERSION or "2.74.0"
local sha512 = "1f098fcbea509a72d19c0d362981b7ddd0e3e4f57cae46dfaa8b8bb783fe9c674ba518754d95fbfb7e5323d579618eb3d2fe4582d10d806bfe2e1995eedac561"
-- Upstream publishes no source tarball or signature; this is GitHub's
-- archive of the release tag, pinned by hash. The hash matches Gentoo's
-- Manifest and Alpine's APKBUILD (sha512).

metadata({
	name = "fastfetch",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A feature-rich and performance oriented neofetch like system information tool",
	website = "https://github.com/fastfetch-cli/fastfetch",
	git = "https://github.com/fastfetch-cli/fastfetch",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "fastfetch contributors",
		website = "https://github.com/fastfetch-cli/fastfetch",
	},
	bins = { "fastfetch" },
	replaces = { "@extra/fastfetch<=2.72.0" },
	scope = "system",
	-- Portable: it needs only glibc and loads everything else with dlopen()
	-- where the host has it. In user or project scope it goes into the
	-- package store, where it finds its presets next to itself
	-- (<exe>/../share).
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	backup = {
		"${usrroot}/etc/xdg/fastfetch/config.jsonc",
	},
	tags = { "c", "cli", "system-info", "fetch" },
	sources = {
		{
			url = "https://github.com/fastfetch-cli/fastfetch/archive/refs/tags/" .. version .. ".tar.gz",
			name = "fastfetch-" .. version .. ".tar.gz",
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
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- Generates the full man page and minifies help.json.
					"zoi:@core/python",
					-- Headers for features fastfetch loads with dlopen() at
					-- runtime; none of these becomes a hard dependency.
					-- Vulkan, EGL/GLX, OpenCL, VA-API/VDPAU, dconf and EET
					-- are built out until Zoidberg has them (the desktop
					-- stack).
					"zoi:@core/dbus",
					"zoi:@core/glib2",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/libdrm",
					"zoi:@core/lua",
					"zoi:@core/sqlite",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/zlib",
					-- Image logos: ImageMagick 7 decodes them, chafa draws
					-- them as text (sixel and kitty output too).
					"zoi:@main/chafa:dev",
					"zoi:@main/imagemagick:dev",
					-- linked: the JSON configuration and output
					"zoi:@main/yyjson:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@main/yyjson",
		},
		optional = {
			"zoi:@main/chafa: Image output as ascii art",
			"zoi:@main/imagemagick: Image output using sixel or kitty graphics protocol",
			"zoi:@core/dbus: Bluetooth, Player & Media detection",
			"zoi:@core/elfutils:libelf: st term font detection and fast path of systemd version detection",
			"zoi:@core/glib2: Output for values that are only stored in GSettings",
			"zoi:@core/hwdata: GPU names (pci.ids)",
			"zoi:@core/libdrm: Displays detection",
			"zoi:@core/lua: Lua scripting in format section of JSON config",
			"zoi:@core/sqlite: SQLite integration and Soar package count",
			"zoi:@core/wayland: Wayland display and compositor detection",
			"zoi:@core/xorg/libxcb: X11 display detection (xcb-randr)",
			"zoi:@core/xorg/libxrandr: Multi monitor support",
			"zoi:@core/zlib: Faster image output when using kitty graphics protocol",
			"zoi:@core/parlex:fastfetch: Parlex's logo and default configuration",
		},
	},
})

-- Where package() stages files: the system root in system scope; in user or
-- project scope the package's store directory (Zoi puts shims in front of
-- the programs there).
local function stage_root()
	if ZOI.scope == "system" then
		return LOCATION.ROOT
	end
	return LOCATION.PKGSTORE
end

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { VER = version },
}

-- The Packages module also counts Zoi's packages, as zoi-system and zoi-user
-- (patches/0001; not upstream yet).
function prepare()
	cmd(
		[[
		cd "fastfetch-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/0001-packages-count-Zoi-s-packages.patch"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD, with the system yyjson
	-- (@main/yyjson) as Arch; flashfetch (a hardcoded-config demo binary)
	-- is not built, as Arch and Gentoo do.
	-- Every package manager is counted, as on the hosts it runs on; rpm's
	-- through its SQLite database (no librpm headers here). Image logos
	-- are built as in Arch: ImageMagick 7 and chafa (both loaded with
	-- dlopen() when present), the kitty and iTerm protocols with zlib; sixel
	-- output goes through ImageMagick. FreeType is an Android-only option
	-- upstream.
	cmd(
		[[
		cd "fastfetch-$VER"
		cmake -S . -B _build -G Ninja \
			-DCMAKE_BUILD_TYPE=Release \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DBUILD_FLASHFETCH=OFF \
			-DBUILD_TESTS=OFF \
			-DENABLE_SYSTEM_YYJSON=ON \
			-DENABLE_SQLITE3=ON \
			-DENABLE_RPM=OFF \
			-DENABLE_IMAGEMAGICK6=OFF \
			-DENABLE_IMAGEMAGICK7=ON \
			-DENABLE_IMAGE_LOGO=ON \
			-DENABLE_CHAFA=ON \
			-DENABLE_SIXEL=OFF \
			-DENABLE_ZLIB=ON \
			-DENABLE_FREETYPE=OFF \
			-DENABLE_VULKAN=OFF \
			-DENABLE_WAYLAND=ON \
			-DENABLE_XCB_RANDR=ON \
			-DENABLE_XRANDR=ON \
			-DENABLE_DRM=ON \
			-DENABLE_VADRM=OFF \
			-DENABLE_VAX11=OFF \
			-DENABLE_VDPAU=OFF \
			-DENABLE_EGL=OFF \
			-DENABLE_GLX=OFF \
			-DENABLE_OPENCL=OFF \
			-DENABLE_DCONF=OFF \
			-DENABLE_EET=OFF \
			-Wno-dev
		cmake --build _build
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	-- Installs presets, shell completions and the man page into a staging
	-- directory; the program and presets go to $DEST, the man page and
	-- completions where each scope's man and shells look. The license it
	-- also installs is staged with zlicense() instead. Parlex's logo and
	-- default config are in @core/parlex:fastfetch.
	cmd(
		[[
		cd "fastfetch-$VER"
		rm -rf _inst
		DESTDIR="$PWD/_inst" cmake --install _build
		install -Dm755 _inst/usr/bin/fastfetch "$DEST/usr/bin/fastfetch"
		mkdir -p "$DEST/usr/share"
		cp -r _inst/usr/share/fastfetch "$DEST/usr/share/"
	]],
		opts
	)

	local inst = "fastfetch-" .. version .. "/_inst/usr/share"
	zman(inst .. "/man/man1/fastfetch.1")
	zshell(inst .. "/bash-completion/completions/fastfetch", "bash")
	zshell(inst .. "/zsh/site-functions/_fastfetch", "zsh")
	zshell(inst .. "/fish/vendor_completions.d/fastfetch.fish", "fish")
	zlicense("fastfetch-" .. version .. "/LICENSE")
end

function test()
	-- The staged fastfetch, without a logo or configuration, reports the
	-- operating system module as JSON.
	cmd(
		[[
		F="$ROOT/usr/bin/fastfetch"
		"$F" --version | grep -qF "$VER"
		"$F" --config none --logo none -s os --format json > fastfetch-test.json
		grep -q '"type": "OS"' fastfetch-test.json
		rm -f fastfetch-test.json
		readelf -d "$F" | grep -q 'libyyjson'
		# The libraries it loads at run time were found at build time.
		features="$("$F" --list-features)"
		for f in wayland xcb-randr xrandr drm gio dbus zlib sqlite3 libelf imagemagick7 chafa; do
			echo "$features" | grep -qx "$f"
		done
		# A user's Zoi store with one package in it.
		mkdir -p zoi-test/zoi/pkgs/store/0-hello/1-1
		touch zoi-test/zoi/pkgs/store/0-hello/1-1/manifest.json
		ln -s 1-1 zoi-test/zoi/pkgs/store/0-hello/latest
		XDG_DATA_HOME="$PWD/zoi-test" "$F" --config none --logo none -s packages --format json |
			grep -q '"zoiUser": 1'
		rm -rf zoi-test
	]],
		opts
	)
	return true
end
