local version = ZOI.VERSION or "0.12.7"
local sha512 = "f792371a9ab7cb8c38be9490b8d150b289f1641236ee1a8073480bfabc22abd7103c24eb43a66e3a7bc0bd6ba012e37fc350d1f3183582ce77a32f8f4ee002a0"
-- Upstream publishes no source tarball or signature for the tag (Arch
-- Linux builds the git tag); this is GitHub's archive of the v0.12.7 tag,
-- pinned by hash. The hash matches Gentoo's Manifest (sha512).

metadata({
	name = "neovim",
	repo = "main",
	version = version,
	revision = "2",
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
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's Neovim stands in for this one.
	compat = {
		commands = { "nvim" },
		hints = { dnf = "neovim", apt = "neovim", pacman = "neovim", zypper = "neovim" },
	},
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
			"zoi:@core/libluv",
			"zoi:@core/libuv",
			"zoi:@core/libvterm",
			"zoi:@core/lua51/lpeg",
			"zoi:@core/luajit",
			"zoi:@core/msgpack-c",
			"zoi:@core/tree-sitter:main",
			"zoi:@core/unibilium",
			"zoi:@core/utf8proc",
			-- The parsers Neovim uses for its own runtime files and help.
			"zoi:@core/tree-sitter-c",
			"zoi:@core/tree-sitter-lua",
			"zoi:@core/tree-sitter-markdown",
			"zoi:@core/tree-sitter-query",
			"zoi:@core/tree-sitter-vim",
			"zoi:@core/tree-sitter-vimdoc",
		},
		-- Arch Linux's optional dependencies (python-pynvim for Python
		-- plugins; xclip, xsel or wl-clipboard for the clipboard) are not
		-- packaged in Zoidberg yet.
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/neovim/neovim/archive/v$VER.tar.gz" \
			-o "neovim-$VER.tar.gz"
		echo "$SHA512  neovim-$VER.tar.gz" | sha512sum -c -
		tar -xf "neovim-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD: every dependency comes from the
	-- system (USE_BUNDLED=OFF), with translations.
	cmd(
		[[
		cd "neovim-$VER"
		cmake \
			-B build \
			-G Ninja \
			-DCMAKE_BUILD_TYPE=RelWithDebInfo \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DUSE_BUNDLED=OFF \
			-DENABLE_TRANSLATIONS=ON \
			-Wno-dev
		cmake --build build --verbose
	]],
		opts
	)
end

function package()
	-- As Arch Linux: the desktop entry, AppStream data and icon; the
	-- parsers are found through /usr/lib/tree_sitter, where the separately
	-- packaged grammars are linked; and the system-wide config adds the
	-- Vim plugin directories (/usr/share/vim/vimfiles) to the runtime path,
	-- through /usr/share/nvim/zoios.lua (archlinux.lua in Arch).
	cmd(
		[[
		cd "neovim-$VER"
		DESTDIR="$ROOT" cmake --install build

		install -Dm644 -t "$ROOT/usr/share/applications" runtime/nvim.desktop
		install -Dm644 -t "$ROOT/usr/share/metainfo" runtime/nvim.appdata.xml
		install -Dm644 -t "$ROOT/usr/share/pixmaps" runtime/nvim.png

		ln -s /usr/lib/tree_sitter "$ROOT/usr/share/nvim/runtime/parser"

		install -Dm644 "$PKGLUADIR/files/sysinit.vim" "$ROOT/etc/xdg/nvim/sysinit.vim"
		install -Dm644 "$PKGLUADIR/files/zoios.lua" "$ROOT/usr/share/nvim/zoios.lua"
		install -d "$ROOT/usr/share/vim"
	]],
		opts
	)
	-- Regenerates the help tags of plugins installed into
	-- /usr/share/nvim/site/pack/dist/start (Arch's nvimdoc pacman hook).
	zcp("${pkgluadir}/hooks/nvimdoc.hook.yaml", "${pkgstore}/hooks/nvim-helptags.hook.yaml")

	zlicense("neovim-" .. version .. "/LICENSE.txt")
end

function test()
	cmd([["$ROOT/usr/bin/nvim" --version]], opts)
	return true
end
