local version = ZOI.VERSION or "1.8.1.3"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball; the hash matches Fedora's sources file (sha512) and
-- Arch Linux's PKGBUILD (sha256). Upstream signs nothing.
local sha512 =
	"cd5f88a347fc7ea9431e235d7151d2007cd37143132eea625f7520b68e703e4c95f99fe6959869b3f0300633f039f666850cf3b0e26d43affd540967a119a3f3"

-- socat, the multipurpose relay, as Arch Linux builds it: OpenSSL and
-- readline support, with Arch Linux's patch (from Linux From Scratch) for
-- OpenSSL 4's opaque ASN1_STRING. kwallet-pam's pam_kwallet_init hands the
-- wallet key to kwalletd through it. Upstream's test.sh needs root and
-- network services (Arch Linux ignores its result), so test() relays data
-- through the staged program instead.

metadata({
	name = "socat",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Multipurpose relay",
	website = "http://www.dest-unreach.org/socat/",
	git = "https://repo.or.cz/socat.git",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Gerhard Rieger",
		website = "http://www.dest-unreach.org/socat/",
	},
	bins = { "filan", "procan", "socat", "socat-broker.sh", "socat-chain.sh", "socat-mux.sh", "socat1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "socat", pacman = "socat", apt = "socat" },
	},
	tags = { "network", "relay", "socket", "cli" },
	sources = {
		{
			-- Upstream serves its downloads over plain HTTP only (its HTTPS
			-- certificate is another site's), so the tarball comes from
			-- Fedora's lookaside cache, addressed by its hash.
			url = "https://src.fedoraproject.org/repo/pkgs/socat/socat-"
				.. version
				.. ".tar.gz/sha512/"
				.. sha512
				.. "/socat-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
		{ path = "patches/socat-1.8.1.3-openssl4_fixes-1.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/readline",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/openssl",
			"zoi:@core/readline",
		},
	},
})

local src = "socat-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/socat-1.8.1.3-openssl4_fixes-1.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--mandir=/usr/share/man" })
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged program: its version and features, and data relayed from
	-- stdin to stdout and through a UNIX socket pair.
	sh.run(
		[[
		s="$ROOT/usr/bin/socat"
		"$s" -V | grep -q "socat version $VER"
		"$s" -V | grep -q '#define WITH_OPENSSL 1'
		"$s" -V | grep -q '#define WITH_READLINE 1'
		readelf -d "$s" | grep -q 'libssl\.so'
		test "$(printf 'hello' | "$s" -u STDIN STDOUT)" = hello
		test "$(printf 'pair' | "$s" - SYSTEM:cat)" = pair
		test -f "$ROOT/usr/share/man/man1/socat.1"
	]],
		{ VER = version }
	)
	return true
end
