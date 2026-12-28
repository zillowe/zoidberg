local version = ZOI.VERSION or "9.0.5"
local sh = REQUIRE("sh")
-- Matches Fedora's sources file (SHA512). Tk does not sign releases. Tk 9.1.0
-- is out (as @core/tcl 9.1.0), but no distribution publishes a SHA-256 or
-- stronger hash of its tarball yet (SourceForge lists only MD5 and SHA-1),
-- so this is the latest 9.0 release, which builds and runs on Tcl 9.1.
local sha512 =
	"dcc759fbf7c96047ad4189392286e2366eda9f0d6ef3439c8a9760e1416aa6a875f56ca697b0cc399870b0114701bd9fe3f7287d3b16c9633075689f88a0496f"
local branch = string.match(version, "^(%d+%.%d+)")

-- As Arch Linux builds it (threads, 64-bit, Xft fonts and the screen saver
-- extension, wish and libtk links, the private headers in
-- /usr/include/tk-private, and tkConfig.sh pointed at the installed
-- locations), plus --disable-zipfs as @core/tcl: Tk 9 otherwise appends its
-- script library to the shared library as a zip, which stripping drops.
-- Without zipfs the library is installed as files in /usr/lib/tk<branch>,
-- so zip is not needed either. Upstream's tests need an X server and are not
-- run (Arch Linux runs none either).

metadata({
	name = "tk",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A windowing toolkit for use with Tcl",
	website = "https://www.tcl-lang.org/",
	git = "https://github.com/tcltk/tk",
	license = "TCL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Tcl Core Team",
		website = "https://www.tcl-lang.org/",
	},
	bins = { "wish" },
	provides = { "libtcl9tk" .. branch .. ".so" },
	-- Zoi records it since 1.42.0 (it has no soname), which would make Tk a
	-- dependency of @core/python, where it is optional.
	provides_exclude = { "libtcl*tk*.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "wish" },
		hints = { dnf = "tk", pacman = "tk" },
	},
	tags = { "c", "tcl", "gui", "toolkit", "x11" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/project/tcl/Tcl/" .. version .. "/tk" .. version .. "-src.tar.gz",
				"https://prdownloads.sourceforge.net/tcl/tk" .. version .. "-src.tar.gz",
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
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/sed",
					"zoi:@core/tcl",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxft:dev",
					"zoi:@core/xorg/libxss:dev",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fontconfig",
			"zoi:@core/glibc",
			"zoi:@core/tcl",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxext",
			"zoi:@core/xorg/libxft",
			"zoi:@core/xorg/libxss",
		},
	},
})

local src = "tk" .. version
local env = { SRC = src, VER = version, BRANCH = branch }

function build()
	sh.run(
		[[
		cd "$SRC/unix"
		./configure \
			--prefix=/usr \
			--mandir=/usr/share/man \
			--with-tcl=/usr/lib \
			--enable-threads \
			--disable-rpath \
			--enable-64bit \
			--enable-xft \
			--enable-xss \
			--disable-zipfs
		make
	]],
		env
	)
end

function package()
	sh.run(
		[[
		top="$PWD/$SRC"
		make -C "$top/unix" INSTALL_ROOT="$ROOT" install install-private-headers
		ln -sf "wish$BRANCH" "$ROOT/usr/bin/wish"
		lib="$(cd "$ROOT/usr/lib" && ls libtcl*tk"$BRANCH".so)"
		ln -sf "$lib" "$ROOT/usr/lib/libtk.so"
		for dir in generic generic/ttk unix; do
			install -dm755 "$ROOT/usr/include/tk-private/$dir"
			install -m644 -t "$ROOT/usr/include/tk-private/$dir" "$top/$dir"/*.h
		done
		sed -e "s#$top/unix#/usr/lib#" -e "s#$top#/usr/include#" -i "$ROOT/usr/lib/tkConfig.sh"
		chmod 644 "$ROOT"/usr/lib/libtkstub*.a
	]],
		env
	)
	zlicense(src .. "/license.terms")
	zdoc(src .. "/README.md")
end

function test()
	-- The staged Tk loads into tclsh and stops at the missing display (no X
	-- server here), so its library and script files are found.
	sh.run(
		[[
		test -x "$ROOT/usr/bin/wish$BRANCH"
		test -f "$ROOT/usr/lib/tk$BRANCH/tk.tcl"
		test -L "$ROOT/usr/lib/libtk.so"
		! grep -q "$PWD" "$ROOT/usr/lib/tkConfig.sh"
		unset DISPLAY WAYLAND_DISPLAY
		out="$(printf 'puts [catch {package require tk} e]\nputs $e\n' |
			LD_LIBRARY_PATH="$ROOT/usr/lib" TCLLIBPATH="$ROOT/usr/lib" tclsh)"
		echo "$out"
		echo "$out" | grep -qi 'display'
	]],
		env
	)
	return true
end
