local version = ZOI.VERSION or "9.1.0"
local sh = REQUIRE("sh")
-- Tk does not sign releases. sha512 computed from the downloaded file; its
-- sha1 matches the one SourceForge publishes for it (d0dc684091133b4d6d87f5bc3e51e24db2c5d49b).
local sha512 =
	"8a0e833b738f418ef380391c89724388a6b0dbbe164ba9e6af0f3a60499d351b7e26dcd9dd0f193884d0da97938de36f0e7d60ef62b06ef5bcd12ea5b3f8cda1"
local branch = string.match(version, "^(%d+%.%d+)")

-- As Arch Linux builds it (threads, 64-bit, Xft fonts and the screen saver
-- extension, wish and libtk links, the private headers in
-- /usr/include/tk-private, and tkConfig.sh pointed at the installed
-- locations), plus --disable-zipfs as @core/tcl: Tk 9 otherwise appends its
-- script library to the shared library as a zip, which stripping drops.
-- Without zipfs the library is installed as files in /usr/lib/tk<branch>,
-- so zip is not needed either. Right-to-left text (HarfBuzz, and the bundled
-- SheenBidi) and alpha blending through XRender are on, as upstream's
-- defaults. Screen reader support is off: it needs ATK and at-spi2-core,
-- which configure only looks for, so they are not build dependencies. Upstream's tests need an X server and are not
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
	-- SheenBidi, in the library, is Apache-2.0.
	license = "TCL AND Apache-2.0",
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
					"zoi:@core/harfbuzz",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/sed",
					"zoi:@core/tcl",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxft:dev",
					"zoi:@core/xorg/libxrender:dev",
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
			"zoi:@core/harfbuzz",
			"zoi:@core/tcl",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxext",
			"zoi:@core/xorg/libxft",
			"zoi:@core/xorg/libxrender",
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
			--enable-bidi \
			--enable-xrender \
			--disable-libcups \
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
	zlicense(src .. "/unix/bidi/LICENSE_SHEENBIDI")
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
		needed="$(readelf -d "$ROOT"/usr/lib/libtcl*tk"$BRANCH".so)"
		for lib in libXft libXrender libXss libharfbuzz; do
			echo "$needed" | grep -qF "$lib.so" || { echo "not linked to $lib" >&2; exit 1; }
		done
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
