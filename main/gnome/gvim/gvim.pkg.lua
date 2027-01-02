local version = ZOI.VERSION or "9.2.1646"
-- The same source and pin as @core/vim. Upstream publishes no release
-- tarballs, only signed git tags; this is GitHub's archive of the tag,
-- pinned by hash. Hashed from a download: Gentoo had not reached this
-- patch level yet, and Arch builds the git tag.
local sha512 = "75b8a6b961e2e90244251501e2dd39fffb95cad78e05d85c7be1e90e36688ac2afd984c0728d0bb65e056c2fed58482d4438aa17126b244bb7f45e72f480c82e"
-- The runtime directory is named after the major and minor version (vim92).
local major, minor = string.match(version, "^(%d+)%.(%d+)")
local versiondir = (major or "9") .. (minor or "2")

-- Arch Linux's gvim (from its vim pkgbase): Vim with the GTK 3 GUI. As in
-- Arch, it replaces the terminal vim rather than sitting beside it: it
-- provides vim and conflicts with @core/vim, and its vim binary is the GUI
-- build (gvim, evim and the other links run it in GUI mode). Arch shares
-- the runtime files between the two through vim-runtime; Zoidberg's
-- @core/vim carries its runtime itself, so gvim carries its own too, with
-- the same /etc/vimrc and help-tags hook. Version and hash must follow
-- @core/vim.

metadata({
	name = "gvim",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Vi Improved, a highly configurable, improved version of the vi text editor (with advanced features, such as a GUI)",
	title = "GVim",
	long_description = [[
GVim is the text editor Vim in a window of its own, with menus, a toolbar and the mouse. It edits as Vim does, with modes, commands and key combinations.

- Highlights the syntax of hundreds of languages
- Undoes and repeats changes without limit
- Splits the window, has tabs and compares files
- Is extended with scripts and plugins

This package also has `vim` for the terminal, and takes the place of the package vim.
]],
	screenshots = {
		{ url = "https://raw.githubusercontent.com/zdohnal/vim/3721a039c891f7985d2502b8d91ed9d12e83af5e/gvim16_9.png", caption = "The main window" },
	},
	categories = { "develop", "utilities" },
	website = "https://www.vim.org",
	license = "Vim",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Bram Moolenaar and the Vim contributors",
		website = "https://www.vim.org",
	},
	bins = {
		"vim",
		"vimdiff",
		"vimtutor",
		"rvim",
		"rview",
		"xxd",
		"gvim",
		"gview",
		"gvimdiff",
		"gvimtutor",
		"rgvim",
		"rgview",
		"evim",
		"eview",
	},
	-- As @core/vim: the original (@core/vi) stays the default, if installed.
	alternatives = {
		{ name = "vi", path = "${usrroot}/usr/bin/vim", link = "${usrroot}/usr/bin/vi", priority = 50 },
		{ name = "ex", path = "${usrroot}/usr/bin/vim", link = "${usrroot}/usr/bin/ex", priority = 50 },
		{ name = "view", path = "${usrroot}/usr/bin/vim", link = "${usrroot}/usr/bin/view", priority = 50 },
	},
	-- As Arch Linux: it stands in for vim, and the two do not coexist
	-- (matched by package name).
	provides = { "vim", "xxd" },
	conflicts = { "vim" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "gvim" },
		hints = { dnf = "vim-X11", pacman = "gvim" },
	},
	backup = {
		"${usrroot}/etc/vimrc",
	},
	tags = { "c", "gui", "gtk", "editor", "vim" },
	sources = {
		{
			url = "https://github.com/vim/vim/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "vim-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acl:dev",
					"zoi:@core/gawk",
					"zoi:@core/gcc",
					"zoi:@core/gpm",
					"zoi:@core/libcanberra",
					"zoi:@core/libgcrypt",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/pixman:dev",
					"zoi:@core/pkgconf",
					-- the Wayland clipboard (configure's default, which
					-- Arch's gvim keeps)
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libice:dev",
					"zoi:@core/xorg/libsm:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@core/zlib",
					"zoi:@main/gnome/gtk3:dev",
					-- Headers for the interpreters vim loads with dlopen()
					-- when present; none becomes a hard dependency.
					"zoi:@core/lua",
					"zoi:@core/perl",
					"zoi:@core/python",
					"zoi:@core/ruby",
					-- No Tcl, as in @core/vim: vim's Tcl interface does not
					-- build against Tcl 9, and Zoidberg's Tcl is 9.
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/acl:libs",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/gpm",
			"zoi:@core/libcanberra",
			"zoi:@core/libgcrypt",
			"zoi:@core/ncurses",
			"zoi:@core/pixman",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libice",
			"zoi:@core/xorg/libsm",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxt",
			"zoi:@core/zlib",
			"zoi:@main/gnome/gtk3",
		},
		optional = {
			"zoi:@core/lua: Lua language support",
			"zoi:@core/perl: Perl language support",
			"zoi:@core/python: Python language support",
			"zoi:@core/ruby: Ruby language support",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { VER = version, VERSIONDIR = versiondir },
}

function prepare()
	cmd(
		[[
		cd "vim-$VER/src"
		# As Arch Linux: the global vimrc is /etc/vimrc.
		sed -E 's|^.*(#define SYS_.*VIMRC_FILE.*").*$|\1|g' -i feature.h
		sed -E 's|^.*(#define VIMRC_FILE.*").*$|\1|g' -i feature.h
		autoconf
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's gvim, credited to Zoidberg, without Tcl
	-- (see the dependencies).
	cmd(
		[[
		cd "vim-$VER"
		./configure \
			--prefix=/usr \
			--localstatedir=/var/lib/vim \
			--with-features=huge \
			--with-compiledby='Zoidberg (ZoiOS)' \
			--enable-gpm \
			--enable-acl \
			--with-x=yes \
			--enable-gui=gtk3 \
			--enable-multibyte \
			--enable-cscope \
			--enable-netbeans \
			--enable-perlinterp=dynamic \
			--enable-python3interp=dynamic \
			--enable-rubyinterp=dynamic \
			--enable-luainterp=dynamic \
			--disable-tclinterp \
			--enable-canberra
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "vim-$VER"
		make -j1 VIMRCLOC=/etc DESTDIR="$ROOT" install

		# ex and view are alternatives (see metadata()).
		rm "$ROOT"/usr/bin/ex "$ROOT"/usr/bin/view
		find "$ROOT/usr/share/man" -type d -name man1 | while read -r mandir; do
			rm -f "$mandir/ex.1" "$mandir/view.1"
		done

		install -Dm644 runtime/ftplugin/logtalk.dict \
			"$ROOT/usr/share/vim/vim$VERSIONDIR/ftplugin/logtalk.dict"
		install -Dm644 "$PKGLUADIR/files/vimrc" "$ROOT/etc/vimrc"
		install -Dm644 "$PKGLUADIR/files/zoios.vim" \
			"$ROOT/usr/share/vim/vimfiles/zoios.vim"
	]],
		opts
	)
	-- Regenerates the help tags of plugins installed into vimfiles/doc
	zcp("${pkgluadir}/hooks/vimdoc.hook.yaml", "${pkgstore}/hooks/vim-helptags.hook.yaml")

	zlicense("vim-" .. version .. "/runtime/doc/uganda.txt", "license.txt")
end

function test()
	-- Arch Linux runs upstream's test suite on the terminal build only
	-- (@core/vim runs it). Here: the staged vim is the GTK 3 build, its
	-- GUI links are in place, and it edits a file in Ex mode without any
	-- configuration (no display needed).
	cmd(
		[[
		V="$ROOT/usr/bin/vim"
		"$V" --version | head -n 1 | grep -q 'VIM - Vi IMproved'
		for command in vi ex view; do
			test ! -e "$ROOT/usr/bin/$command"
		done
		"$V" --version | grep -q 'GTK3 GUI'
		"$V" --version | grep -q '+clipboard'
		readelf -d "$V" | grep -q 'libgtk-3'
		readelf -d "$V" | grep -q 'libcanberra'
		test "$(readlink "$ROOT/usr/bin/gvim")" = vim
		test -f "$ROOT/usr/share/applications/gvim.desktop"
		test -f "$ROOT/usr/share/man/man1/evim.1"
		printf 'zoi one\nzoi two\n' > gvim-test.txt
		"$V" -Nes -u NONE -i NONE -c '%s/zoi/berg/g' -c 'wq' gvim-test.txt
		test "$(cat gvim-test.txt)" = "$(printf 'berg one\nberg two')"
		rm -f gvim-test.txt
	]],
		opts
	)
	return true
end
