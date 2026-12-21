local version = ZOI.VERSION or "0.15.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release), as Arch Linux downloads it.
-- Upstream signs nothing; the hash matches Fedora's sources file (sha512).
local sha512 =
	"11a82ae9f209326b4501c7e6d33c9932b370c4dcacb64d6783140e25688ad6391bbd113e51ee470fd8be12669124eac331593cfd02a040383b4f964ed6ec6154"

-- The glibc NSS module resolving .local host names through Avahi, as Arch
-- Linux builds it (from the shipped configure; Arch only regenerates it).
-- It is not enabled by itself: add mdns_minimal [NOTFOUND=return] before
-- resolve and dns on the hosts line of /etc/nsswitch.conf.

metadata({
	name = "nss-mdns",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "glibc plugin providing host name resolution via mDNS",
	website = "https://github.com/avahi/nss-mdns",
	git = "https://github.com/avahi/nss-mdns",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lennart Poettering and the nss-mdns contributors",
		website = "https://github.com/avahi/nss-mdns",
	},
	provides = { "libnss_mdns.so", "libnss_mdns4.so", "libnss_mdns6.so", "libnss_mdns_minimal.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnss_mdns_minimal.so.2" },
		hints = { dnf = "nss-mdns", pacman = "nss-mdns", apt = "libnss-mdns" },
	},
	tags = { "c", "library", "nss", "mdns", "network" },
	sources = {
		{
			url = "https://github.com/avahi/nss-mdns/releases/download/v"
				.. version
				.. "/nss-mdns-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- upstream's unit tests
					"zoi:@core/check",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			-- The module asks avahi-daemon over its socket.
			"zoi:@main/avahi",
		},
	},
})

local src = "nss-mdns-" .. version

function build()
	autotools.configure(src, { "--sysconfdir=/etc", "--localstatedir=/var" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	autotools.check(src)
	sh.run([[
		for m in mdns mdns4 mdns6 mdns_minimal mdns4_minimal mdns6_minimal; do
			test -e "$ROOT/usr/lib/libnss_$m.so.2"
		done
	]])
	return true
end
