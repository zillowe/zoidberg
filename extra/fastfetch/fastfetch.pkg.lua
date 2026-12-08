local version = ZOI.VERSION or "2.72.0"
local sha512 = "155cd0a3ceddb76ef2036640314e2b57c5184bc9379afbbc5764d5d041983c65849bb8ca6a5a096ffe34603c9a21f4571332d4514f0bb1e30347d56f7d3fad13"
-- Upstream publishes no source tarball or signature; this is GitHub's
-- archive of the 2.72.0 tag, pinned by hash. The hash matches Gentoo's
-- Manifest and Alpine's APKBUILD (sha512).

metadata({
	name = "fastfetch",
	repo = "extra",
	version = version,
	revision = "2",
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- Generates the full man page and minifies help.json.
					"zoi:@core/python",
					-- Headers for features fastfetch loads with dlopen() at
					-- runtime; none of these becomes a hard dependency.
					-- Graphics, image and desktop-settings features are
					-- built out: Zoidberg has none of their headers.
					"zoi:@core/dbus",
					"zoi:@core/glib2",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/lua",
					"zoi:@core/sqlite",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		optional = {
			"zoi:@core/hwdata: GPU names (pci.ids)",
			"zoi:@core/sqlite: SQLite integration and Soar package count",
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
	env = { DEST = stage_root(), VER = version, SHA512 = sha512 },
}

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/fastfetch-cli/fastfetch/archive/refs/tags/$VER.tar.gz" \
			-o "fastfetch-$VER.tar.gz"
		echo "$SHA512  fastfetch-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	cmd([[tar -xf "fastfetch-$VER.tar.gz"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD, except that yyjson is the copy
	-- bundled with fastfetch (no system yyjson in Zoidberg) and flashfetch
	-- (a hardcoded-config demo binary) is not built, as Arch and Gentoo do.
	-- Every package manager is counted, as on the hosts it runs on; rpm's
	-- through its SQLite database (no librpm headers here).
	cmd(
		[[
		cd "fastfetch-$VER"
		cmake -S . -B _build -G Ninja \
			-DCMAKE_BUILD_TYPE=Release \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DBUILD_FLASHFETCH=OFF \
			-DBUILD_TESTS=OFF \
			-DENABLE_SYSTEM_YYJSON=OFF \
			-DENABLE_SQLITE3=ON \
			-DENABLE_RPM=OFF \
			-DENABLE_IMAGEMAGICK6=OFF \
			-DENABLE_IMAGEMAGICK7=OFF \
			-DENABLE_IMAGE_LOGO=OFF \
			-DENABLE_CHAFA=OFF \
			-DENABLE_SIXEL=OFF \
			-DENABLE_ZLIB=OFF \
			-DENABLE_FREETYPE=OFF \
			-DENABLE_VULKAN=OFF \
			-DENABLE_WAYLAND=OFF \
			-DENABLE_XCB_RANDR=OFF \
			-DENABLE_XRANDR=OFF \
			-DENABLE_DRM=OFF \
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
	cmd([["$ROOT/usr/bin/fastfetch" --version]], opts)
	return true
end
