local version = ZOI.VERSION or "9.2.1646"
local sha512 = "75b8a6b961e2e90244251501e2dd39fffb95cad78e05d85c7be1e90e36688ac2afd984c0728d0bb65e056c2fed58482d4438aa17126b244bb7f45e72f480c82e"
-- Upstream publishes no release tarballs, only signed git tags; this is
-- GitHub's archive of the tag, pinned by hash. Hashed from a download
-- (Arch Linux builds the git tag).
-- The runtime directory is named after the major and minor version (vim92).
local major, minor = string.match(version, "^(%d+)%.(%d+)")
local versiondir = (major or "9") .. (minor or "2")

metadata({
	name = "vim",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Vi Improved, a highly configurable, improved version of the vi text editor",
	title = "Vim",
	long_description = [[
Vim is a text editor for the terminal, made for editing with the keyboard. It is an improved version of vi, the editor of Unix systems.

- Has modes: keys write text in one and are commands in another
- Highlights the syntax of hundreds of languages
- Undoes and repeats changes without limit
- Splits the screen into windows and tabs, and compares files
- Is extended with scripts and plugins

`vimtutor` teaches the basics in about half an hour.
]],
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
	bins = { "vim", "vimdiff", "vimtutor", "rvim", "rview", "xxd" },
	-- The default stays the original (@core/vi, priority 100), if installed.
	-- Vim does what the name it is run by says.
	alternatives = {
		{ name = "vi", path = "${usrroot}/usr/bin/vim", link = "${usrroot}/usr/bin/vi", priority = 50 },
		{ name = "ex", path = "${usrroot}/usr/bin/vim", link = "${usrroot}/usr/bin/ex", priority = 50 },
		{ name = "view", path = "${usrroot}/usr/bin/vim", link = "${usrroot}/usr/bin/view", priority = 50 },
	},
	provides = { "xxd" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "vim" },
		hints = { dnf = "vim-enhanced", pacman = "vim" },
	},
	backup = {
		"${usrroot}/etc/vimrc",
	},
	tags = { "c", "cli", "editor", "vim" },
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
					"zoi:@core/libgcrypt",
					"zoi:@core/libselinux",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/zlib",
					-- Headers for the interpreters vim loads with dlopen()
					-- when present; none becomes a hard dependency.
					"zoi:@core/lua",
					"zoi:@core/perl",
					"zoi:@core/python",
					"zoi:@core/ruby",
					-- No Tcl: vim's Tcl interface does not build against
					-- Tcl 9 (it uses _ANSI_ARGS_ and TCL_CHANNEL_VERSION_2,
					-- both removed), and Zoidberg's Tcl is 9. Arch Linux
					-- still ships Tcl 8.6.
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/acl:libs",
			"zoi:@core/glibc",
			"zoi:@core/gpm",
			"zoi:@core/libgcrypt",
			"zoi:@core/libselinux",
			"zoi:@core/ncurses",
			"zoi:@core/zlib",
		},
		optional = {
			"zoi:@core/perl: Perl language support",
			"zoi:@core/python: Python language support",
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
	-- Options follow Arch Linux's terminal vim, credited to Zoidberg. Arch's
	-- GUI build (gvim) is its own recipe, @main/gnome/gvim.
	cmd(
		[[
		cd "vim-$VER"
		./configure \
			--prefix=/usr \
			--localstatedir=/var/lib/vim \
			--with-features=huge \
			--with-compiledby='Zoidberg (ZoiOS)' \
			--with-wayland=no \
			--enable-gpm \
			--enable-acl \
			--enable-selinux \
			--with-x=no \
			--disable-gui \
			--disable-pixman \
			--enable-multibyte \
			--enable-cscope \
			--enable-netbeans \
			--enable-perlinterp=dynamic \
			--enable-python3interp=dynamic \
			--enable-rubyinterp=dynamic \
			--enable-luainterp=dynamic \
			--disable-tclinterp \
			--disable-canberra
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

		# ex and view are alternatives (see metadata()); evim needs a GUI.
		rm "$ROOT"/usr/bin/ex "$ROOT"/usr/bin/view
		find "$ROOT/usr/share/man" -type d -name man1 | while read -r mandir; do
			rm -f "$mandir/ex.1" "$mandir/view.1" "$mandir/evim.1"
		done
		rm -f "$ROOT/usr/share/applications/gvim.desktop"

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
	-- Upstream's test suite, as Arch Linux's check() runs it (TERM=xterm,
	-- serially); then the staged vim edits a file in Ex mode, without any
	-- configuration. As root (Zoidberg's CI), five tests are left out: two
	-- expect files without write permission to be out of reach, three
	-- modelines, which vim turns off for root. The syntax tests need them
	-- too, and turn them on.
	cmd(
		[[
		if [ "$(id -u)" = 0 ]; then
			export TEST_SKIP_PAT='Test_confirm_write_ro()\|Test_delete_rf()\|Test_tabpanel_no_modeline()\|Test_switchbuf()\|Test_modeline_nowrap_lcs_extends()'
			sed -i 's/-Nu NONE -S Xtestscript/-Nu NONE --cmd let\&ml=1 -S Xtestscript/' \
				"vim-$VER/runtime/syntax/testdir/runtest.vim"
			grep -q 'cmd let&ml=1' "vim-$VER/runtime/syntax/testdir/runtest.vim"
		fi
		TERM=xterm make -C "vim-$VER" -j1 test
		unset TEST_SKIP_PAT
		V="$ROOT/usr/bin/vim"
		"$V" --version | head -n 1 | grep -q 'VIM - Vi IMproved'
		for command in vi ex view; do
			test ! -e "$ROOT/usr/bin/$command"
		done
		printf 'zoi one\nzoi two\n' > vim-test.txt
		"$V" -Nes -u NONE -i NONE -c '%s/zoi/berg/g' -c 'wq' vim-test.txt
		test "$(cat vim-test.txt)" = "$(printf 'berg one\nberg two')"
		rm -f vim-test.txt
	]],
		opts
	)
	return true
end
