local version = ZOI.VERSION or "0.6"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (not signed); the hash matches nixpkgs'
-- mod_dnssd expression (sha256), the only published hash stronger than
-- MD5 for it (Arch Linux publishes a BLAKE2 sum).
local sha256 = "2cd171d76eba398f03c1d5bcc468a1756f4801cd8ed5bd065086e4374997c5aa"

-- Zeroconf for the Apache HTTP Server, as Arch Linux builds it: mod_dnssd
-- announces httpd's virtual hosts and user directories over DNS-SD through
-- Avahi. gnome-user-share's WebDAV server announces the shared folder
-- with it. With Arch Linux's port to the httpd 2.4 unixd API (patches/),
-- configure regenerated as Arch does; the module is installed by hand into
-- httpd's modules directory, as Arch. test() checks the staged module.

metadata({
	name = "mod_dnssd",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Zeroconf module for Apache",
	website = "https://0pointer.de/lennart/projects/mod_dnssd/",
	git = "https://git.0pointer.net/mod_dnssd.git",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lennart Poettering",
		website = "https://0pointer.de/lennart/",
	},
	bins = {},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "mod_dnssd", pacman = "mod_dnssd", apt = "libapache2-mod-dnssd" },
	},
	tags = { "c", "apache", "module", "zeroconf", "avahi" },
	sources = {
		{
			url = "https://0pointer.de/lennart/projects/mod_dnssd/mod_dnssd-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
		{ path = "patches/fix_undefined_reference.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/apache:dev",
					"zoi:@main/apr-util:dev",
					"zoi:@main/apr:dev",
					"zoi:@main/avahi:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@main/apache",
			"zoi:@main/apr",
			"zoi:@main/avahi",
		},
	},
})

local src = "mod_dnssd-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			patch -Np1 -i ../fix_undefined_reference.patch
			autoreconf -fiv
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run([[
			cd "$SRC"
			./configure --prefix=/usr --sysconfdir=/etc --localstatedir=/var --disable-lynx
			make -j"$(nproc)"
		]], { SRC = src })
	end)
end

function package()
	sh.run([[install -Dm755 "$SRC/src/.libs/mod_dnssd.so" "$ROOT/usr/lib/httpd/modules/mod_dnssd.so"]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged module links Avahi and carries httpd's module record.
	sh.run([[
		m="$ROOT/usr/lib/httpd/modules/mod_dnssd.so"
		readelf -d "$m" | grep -q 'libavahi-client'
		nm -D --defined-only "$m" | grep -q 'dnssd_module'
	]])
	return true
end
