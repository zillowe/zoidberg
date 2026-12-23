local version = ZOI.VERSION or "26.1.0"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's sha512sums (Arch Linux builds the signed git tag
-- instead); the release is also checked against its signature, made with
-- the key Arch Linux lists for the tag.
local sha512 =
	"e78e6c3a149c0bddc000f7b00a7c06289fb7e6cf490ca422e4fff4362d823be05f8216eb12ad8e3f125daca02508e4ede307ee1245b239d96db7f9179ef43337"
-- Alan Coopersmith, who signs X.Org releases (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}
-- Arch Linux's xvfb-run (Debian's script with Fedora's updates) and its
-- manual page, from the packaging repository's tag for 26.1.0-4; both
-- match the sha512sums of that PKGBUILD.
local arch_tag = "26.1.0-4"
local xvfb_run_sha512 =
	"672375cb5028ba9cda286e317d17bd8c9a9039483e7f79c21f223fd08ba07655729e9f59a082f4b8f5d8de45a77a9e9affce1002fb8c6657e26ef1a490654e49"
local xvfb_run_man_sha512 =
	"de5e2cb3c6825e6cf1f07ca0d52423e17f34d70ec7935e9dd24be5fb9883bf1e03b50ff584931bd3b41095c510ab2aa44d2573fd5feaebdcb59363b65607ff22"

-- As Arch Linux's xorg-server-xvfb: the virtual framebuffer X server, with
-- GLX (Mesa's software rasteriser), XDMCP, the SECURITY extension and IPv6,
-- and xvfb-run, which test suites use to get a display. Only Xvfb is built
-- from the X.Org server: Parlex runs Wayland sessions only, so there is no
-- Xorg, Xephyr or Xnest. What Arch Linux puts in xorg-server-common is
-- shipped by @main/xorg/xwayland (the protocol error table and the Xserver
-- manual page, which Xvfb only reads for nicer error messages), so it is
-- left out here; its dependencies (xkbcomp and the XKB data) are this
-- package's too.

metadata({
	name = "xvfb",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Virtual framebuffer X server, and xvfb-run",
	website = "https://www.x.org/",
	git = "https://gitlab.freedesktop.org/xorg/xserver",
	-- As Arch Linux: the server's notices (COPYING); xvfb-run is
	-- GPL-2.0.
	license = "BSD-3-Clause AND HPND AND HPND-sell-variant AND ICU AND ISC AND MIT AND MIT-open-group AND NTP AND SGI-B-2.0 AND SMLNJ AND X11 AND X11-distribute-modifications-variant AND GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	bins = { "Xvfb", "xvfb-run" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "Xvfb", "xvfb-run" },
		hints = { dnf = "xorg-x11-server-Xvfb", pacman = "xorg-server-xvfb", apt = "xvfb" },
	},
	tags = { "c", "x11", "xorg", "display-server", "testing" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/archive/individual/xserver/xorg-server-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
		{
			url = "https://gitlab.archlinux.org/archlinux/packaging/packages/xorg-server/-/raw/"
				.. arch_tag
				.. "/xvfb-run",
			sha512 = xvfb_run_sha512,
		},
		{
			url = "https://gitlab.archlinux.org/archlinux/packaging/packages/xorg-server/-/raw/"
				.. arch_tag
				.. "/xvfb-run.1",
			sha512 = xvfb_run_man_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libdrm",
					"zoi:@core/libtirpc",
					"zoi:@core/libunwind",
					"zoi:@core/meson",
					"zoi:@core/nettle",
					"zoi:@core/ninja",
					"zoi:@core/pixman:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/font-util",
					"zoi:@core/xorg/libxau:dev",
					"zoi:@core/xorg/libxdmcp:dev",
					"zoi:@core/xorg/libxkbfile:dev",
					"zoi:@core/xorg/libxshmfence:dev",
					"zoi:@core/xorg/xorgproto",
					"zoi:@core/xorg/xtrans",
					"zoi:@main/libepoxy",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
					"zoi:@main/xorg/libxcvt",
					"zoi:@main/xorg/libxfont2:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libtirpc",
			"zoi:@core/libunwind",
			"zoi:@core/nettle",
			"zoi:@core/pixman",
			"zoi:@core/xorg/libxau",
			"zoi:@core/xorg/libxdmcp",
			"zoi:@main/libglvnd",
			"zoi:@main/mesa",
			"zoi:@main/xorg/libxfont2",
			-- what Arch Linux's xorg-server-common brings: the keymap
			-- compiler and the XKB data it reads
			"zoi:@core/xkeyboard-config",
			"zoi:@main/xorg/xkbcomp",
			-- xvfb-run: xauth, mcookie and getopt (util-linux), fmt
			"zoi:@core/coreutils",
			"zoi:@core/util-linux",
			"zoi:@core/xorg/xauth",
		},
	},
	test = {
		required = {
			"zoi:@main/xorg/xdpyinfo",
			-- what the staged server and xvfb-run start (see runtime)
			"zoi:@core/util-linux",
			"zoi:@core/xkeyboard-config",
			"zoi:@core/xorg/xauth",
			"zoi:@main/xorg/xkbcomp",
		},
	},
})

local src = "xorg-server-" .. version

function build()
	meson.setup(src, "build", {
		"-Dxorg=false",
		"-Dxephyr=false",
		"-Dxnest=false",
		"-Dxvfb=true",
		"-Dglamor=false",
		"-Dipv6=true",
		"-Dxdmcp=true",
		"-Dxcsecurity=true",
		"-Dglx=true",
		"-Ddtrace=false",
		"-Dlibunwind=true",
		"-Dxkb_dir=/usr/share/X11/xkb",
		"-Dxkb_output_dir=/var/lib/xkb",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	-- @main/xorg/xwayland ships these (Arch Linux's xorg-server-common).
	sh.run([[
		rm -f "$ROOT/usr/lib/xorg/protocol.txt" "$ROOT/usr/share/man/man1/Xserver.1"
		if [ -d "$ROOT/usr/lib/xorg" ]; then
			rmdir --ignore-fail-on-non-empty "$ROOT/usr/lib/xorg"
		fi
		install -Dm755 xvfb-run "$ROOT/usr/bin/xvfb-run"
		install -Dm644 xvfb-run.1 "$ROOT/usr/share/man/man1/xvfb-run.1"
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests need the full server build; as Arch Linux's check()
	-- runs none, the staged server is started under xvfb-run, and a client
	-- sees its version, screen and GLX. Xvfb has no -version, and
	-- xdpyinfo leaves out a last number of 0.
	sh.run(
		[[
		export PATH="$ROOT/usr/bin:$PATH"
		xvfb-run -a -e "$PWD/xvfb.log" -s '-screen 0 800x600x24' xdpyinfo > xdpyinfo.out || {
			cat xvfb.log >&2
			exit 1
		}
		grep '^X.Org version:' xdpyinfo.out
		grep -q "^X.Org version: ${VER%.*}" xdpyinfo.out
		grep -q 'dimensions: *800x600 pixels' xdpyinfo.out
		grep -q GLX xdpyinfo.out
		test ! -e "$ROOT/usr/bin/Xorg"
		test ! -e "$ROOT/usr/lib/xorg/protocol.txt"
		ls "$ROOT"/usr/share/man/man1/Xvfb.1* "$ROOT"/usr/share/man/man1/xvfb-run.1 >/dev/null
	]],
		{ VER = version }
	)
	return true
end
