local version = ZOI.VERSION or "2.1.6"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- SourceForge's release tarball; the hash matches Fedora's sources file
-- and Alpine Linux's APKBUILD (sha512). Upstream signs nothing.
local sha512 =
	"e0400a8f4f6ce27af064ea9755f031280d662bd3bae1b504734669371a07e8bb1f89e4af2877ce68412fe61306f5e50dc7ad8d8df5483eb30075a043cbceba62"

-- Dmitry Butskoy's traceroute (the "new" Linux traceroute: UDP, ICMP,
-- TCP SYN, DCCP and raw methods, IPv4 and IPv6), as Arch Linux builds
-- it, with Arch's patch (patches/) that sorts the link order for
-- reproducible builds. Unprivileged users can trace with the default UDP
-- method and with ICMP (-I) through ping sockets; the TCP and raw methods
-- need root or CAP_NET_RAW.

metadata({
	name = "traceroute",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tracks the route taken by packets over an IP network",
	website = "https://traceroute.sourceforge.net",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dmitry Butskoy",
		website = "https://traceroute.sourceforge.net",
	},
	bins = { "traceroute" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "traceroute" },
		hints = { dnf = "traceroute", pacman = "traceroute", apt = "traceroute" },
	},
	tags = { "c", "cli", "networking", "diagnostics" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/traceroute/traceroute-" .. version .. ".tar.gz",
				"https://src.fedoraproject.org/repo/pkgs/traceroute/traceroute-" .. version .. ".tar.gz/sha512/" .. sha512 .. "/traceroute-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "traceroute-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/reproducible-build.patch"]], { SRC = src })
	end)
end

function build()
	sh.run(
		[[
		cd "$SRC"
		make -j"$(nproc)" CFLAGS="${CFLAGS:-}" CPPFLAGS="${CPPFLAGS:-}" LDFLAGS="${LDFLAGS:-}"
	]],
		{ SRC = src }
	)
end

function package()
	-- What upstream's `make prefix=/usr install` installs (the program
	-- and its manual page), without its install rules' owner handling.
	sh.run(
		[[
		install -Dm755 "$SRC/traceroute/traceroute" "$ROOT/usr/bin/traceroute"
		install -Dm644 "$SRC/traceroute/traceroute.8" "$ROOT/usr/share/man/man8/traceroute.8"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
	zdoc(src .. "/README")
	zdoc(src .. "/ChangeLog")
end

function test()
	-- Upstream has no tests. A trace to the loopback address with the
	-- default (unprivileged UDP) method reaches it in one hop.
	sh.run(
		[[
		T="$ROOT/usr/bin/traceroute"
		"$T" -V 2>&1 | grep -F "$VER"
		out="$("$T" -n -q 1 -w 1 -m 2 127.0.0.1)"
		printf '%s\n' "$out"
		printf '%s\n' "$out" | grep -q '^ 1  127\.0\.0\.1'
	]],
		{ VER = version }
	)
	return true
end
