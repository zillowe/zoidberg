local version = ZOI.VERSION or "0.12.7"
local sha512 = "f792371a9ab7cb8c38be9490b8d150b289f1641236ee1a8073480bfabc22abd7103c24eb43a66e3a7bc0bd6ba012e37fc350d1f3183582ce77a32f8f4ee002a0"
-- Upstream publishes no source tarball or signature for the tag (Arch
-- Linux builds the git tag); this is GitHub's archive of the v0.12.7 tag,
-- pinned by hash. The hash matches Gentoo's Manifest (sha512).

metadata({
	name = "neovim",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Fork of Vim aiming to improve user experience, plugins, and GUIs",
	website = "https://neovim.io",
	git = "https://github.com/neovim/neovim",
	license = "Apache-2.0 AND Vim",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Neovim contributors",
		website = "https://neovim.io",
	},
	bins = { "nvim" },
	provides = { "nvim", "vim-plugin-runtime" },
	scope = "system",
	-- Portable: LPeg and the parsers Neovim needs are built in (as upstream's
	-- own builds do), the host provides glibc (its compat table), and the
	-- libraries a host often lacks (libuv, LuaJIT, tree-sitter, ...) are
	-- installed privately. Neovim finds its runtime files relative to
	-- itself, so in user or project scope it runs from the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	backup = {
		"${usrroot}/etc/xdg/nvim/sysinit.vim",
	},
	tags = { "editor", "vim", "terminal" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/lua51/mpack",
					-- The libraries Neovim is built against (no bundled copies).
					"zoi:@core/libluv",
					"zoi:@core/utf8proc",
					"zoi:@core/libuv",
					"zoi:@core/libvterm",
					"zoi:@core/lua51/lpeg",
					"zoi:@core/luajit",
					"zoi:@core/msgpack-c",
					"zoi:@core/tree-sitter",
					"zoi:@core/unibilium",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gcc:libgcc",
			-- What nvim links. LPeg and the parsers for its own runtime files
			-- and help are built in; libvterm and msgpack-c are no longer
			-- used by it.
			"zoi:@core/libluv",
			"zoi:@core/libnsl",
			"zoi:@core/libuv",
			"zoi:@core/luajit",
			"zoi:@core/tree-sitter:main",
			"zoi:@core/unibilium",
			"zoi:@core/utf8proc",
		},
		-- Arch Linux's optional dependencies (python-pynvim for Python
		-- plugins; xclip, xsel or wl-clipboard for the clipboard) are not
		-- packaged in Zoidberg yet.
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- Where package() stages files: the system root in system scope; in user or
-- project scope the package's store directory (Zoi puts shims in front of
-- the programs there).
local function stage_root()
	if ZOI.scope == "system" then
		return LOCATION.ROOT
	end
	return LOCATION.PKGSTORE
end

-- Where nvim finds libraries Zoi installed privately, relative to it (Zoi
-- before 1.31 does not define ZOI.PRIVATE_RPATH).
local private_rpath = ZOI.PRIVATE_RPATH or "$ORIGIN/../lib/zoi-private"

local opts = {
	check = true,
	env = { DEST = stage_root(), VER = version, SHA512 = sha512, PRIVATE_RPATH = private_rpath },
}

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/neovim/neovim/archive/v$VER.tar.gz" \
			-o "neovim-$VER.tar.gz"
		echo "$SHA512  neovim-$VER.tar.gz" | sha512sum -c -
		tar -xf "neovim-$VER.tar.gz"
		# LPeg and the parsers Neovim builds in, at the URLs and SHA-256 its
		# release pins in cmake.deps/deps.txt, where its dependency build
		# looks for them (so it downloads nothing itself).
		cd "neovim-$VER"
		for dep in LPEG TREESITTER_C TREESITTER_LUA TREESITTER_VIM \
			TREESITTER_VIMDOC TREESITTER_QUERY TREESITTER_MARKDOWN; do
			url=$(awk -v key="${dep}_URL" '$1 == key { print $2 }' cmake.deps/deps.txt)
			sha=$(awk -v key="${dep}_SHA256" '$1 == key { print $2 }' cmake.deps/deps.txt)
			test -n "$url" && test -n "$sha"
			dir=".deps/build/downloads/$(echo "$dep" | tr 'A-Z' 'a-z')"
			mkdir -p "$dir"
			curl -sSfL --retry 3 --retry-all-errors "$url" -o "$dir/${url##*/}"
			echo "$sha  $dir/${url##*/}" | sha256sum -c -
		done
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD: the system's libraries
	-- (USE_BUNDLED=OFF), with translations. LPeg (static, linked into nvim)
	-- and the parsers come from Neovim's own dependency build instead: the
	-- system's lpeg.so has no shared object name, so nvim recorded its full
	-- path, which only ZoiOS has. The RUNPATH finds private libraries; CMake
	-- sets it when installing, without a shell.
	cmd(
		[[
		cd "neovim-$VER"
		cmake -S cmake.deps -B .deps -G Ninja \
			-DUSE_BUNDLED=OFF \
			-DUSE_BUNDLED_LPEG=ON \
			-DUSE_BUNDLED_TS_PARSERS=ON
		cmake --build .deps
		# GNUInstallDirs picks lib64 here (as on any system it does not
		# know as Arch or Debian); the main build is told lib, as Arch does.
		lpeg=$(find "$PWD/.deps/usr" -name liblpeg.a | head -n 1)
		test -n "$lpeg"
		cmake \
			-B build \
			-G Ninja \
			-DCMAKE_BUILD_TYPE=RelWithDebInfo \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_INSTALL_LIBDIR=lib \
			-DCMAKE_INSTALL_RPATH="$PRIVATE_RPATH" \
			-DUSE_BUNDLED=OFF \
			-DLPEG_LIBRARY="$lpeg" \
			-DENABLE_TRANSLATIONS=ON \
			-Wno-dev
		cmake --build build --verbose
	]],
		opts
	)
end

function package()
	-- As Arch Linux: the desktop entry, AppStream data and icon, and the
	-- system-wide config adding the Vim plugin directories
	-- (/usr/share/vim/vimfiles) to the runtime path, through
	-- /usr/share/nvim/zoios.lua (archlinux.lua in Arch). The built-in
	-- parsers go into the runtime directory, which nvim finds relative to
	-- itself (its library directory is /usr/lib/nvim whenever that exists,
	-- the host's own included); /usr/lib/nvim/parser links to
	-- /usr/lib/tree_sitter, where the separately packaged grammars are.
	cmd(
		[[
		cd "neovim-$VER"
		DESTDIR="$DEST" cmake --install build

		install -Dm644 -t "$DEST/usr/share/applications" runtime/nvim.desktop
		install -Dm644 -t "$DEST/usr/share/metainfo" runtime/nvim.appdata.xml
		install -Dm644 -t "$DEST/usr/share/pixmaps" runtime/nvim.png

		install -d "$DEST/usr/share/nvim/runtime/parser"
		mv "$DEST/usr/lib/nvim/parser/"*.so "$DEST/usr/share/nvim/runtime/parser/"
		rmdir "$DEST/usr/lib/nvim/parser"
		ln -s /usr/lib/tree_sitter "$DEST/usr/lib/nvim/parser"

		install -Dm644 "$PKGLUADIR/files/sysinit.vim" "$DEST/etc/xdg/nvim/sysinit.vim"
		install -Dm644 "$PKGLUADIR/files/zoios.lua" "$DEST/usr/share/nvim/zoios.lua"
		install -d "$DEST/usr/share/vim"
	]],
		opts
	)
	-- Regenerates the help tags of plugins installed into
	-- /usr/share/nvim/site/pack/dist/start (Arch's nvimdoc pacman hook).
	zcp("${pkgluadir}/hooks/nvimdoc.hook.yaml", "${pkgstore}/hooks/nvim-helptags.hook.yaml")

	zlicense("neovim-" .. version .. "/LICENSE.txt")
end

function test()
	-- LPeg is built in, every built-in parser loads from the runtime
	-- directory, and nvim looks for private libraries.
	cmd(
		[[
		"$ROOT/usr/bin/nvim" --version
		cat > nvim-test.lua <<'LUA'
assert(vim.lpeg.match(vim.lpeg.P("zoi"), "zoidberg") == 4)
for _, lang in ipairs({ "c", "lua", "markdown", "markdown_inline", "query", "vim", "vimdoc" }) do
	vim.treesitter.language.add(lang)
	vim.treesitter.language.inspect(lang)
end
LUA
		"$ROOT/usr/bin/nvim" --clean -l nvim-test.lua
		readelf -d "$ROOT/usr/bin/nvim" | grep -q 'zoi-private'
		! readelf -d "$ROOT/usr/bin/nvim" | grep -q 'lpeg.so'
	]],
		opts
	)
	return true
end
