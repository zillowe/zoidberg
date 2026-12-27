local version = ZOI.VERSION or "1.1.7"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The same netfilter.org release tarball as @core/nftables (keep the two at
-- one version), pinned by the hash core/nftables uses and checked against
-- its signature with the Netfilter Core Team key Arch Linux lists.
local sha512 =
	"4dc900ad6e74c4ce532df974287bd3d5382ccabcee9e61b7639071abae70c215a8dea04d1f5af6f0f431e5717bd98db12dc858b00b51f284a17b488ef648b73d"
-- Netfilter Core Team, who sign the releases (listed by Arch Linux).
local signing_keys = { "8C5F7146A1757A65E2422A94D70D1A666ACF2B21" }

-- The nftables Python module (libnftables through ctypes), which firewalld's
-- nftables backend uses. Arch Linux builds it as a wheel from py/ within
-- its nftables package; @core/nftables skips it (core needs no Python
-- runtime), so it is built here on its own from the same release.
--
-- Not named nftables: Zoi before 1.40 takes two packages of one name and
-- version for one, whatever their repositories, and this one needs the other
-- ("Cycle detected in dependency graph").

metadata({
	name = "python-nftables",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Python bindings for libnftables",
	website = "https://www.netfilter.org/projects/nftables/",
	git = "https://git.netfilter.org/nftables",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Netfilter Core Team",
		website = "https://www.netfilter.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	replaces = { "@main/python/nftables<=1.1.7" },
	types = { "source" },
	zoios = true,
	tags = { "python", "library", "firewall", "netfilter" },
	sources = {
		{
			url = "https://www.netfilter.org/projects/nftables/files/nftables-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		required = {
			-- libnftables.so.1, loaded with ctypes.
			"zoi:@core/nftables",
			"zoi:@core/python",
		},
		optional = {
			"zoi:@core/python/jsonschema:to validate JSON commands",
		},
	},
})

local src = "nftables-" .. version

function build()
	python.build(src .. "/py")
end

function package()
	python.install(src .. "/py")
	zlicense(src .. "/COPYING")
end

function test()
	-- The module and its JSON schema, as installed.
	sh.run([[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c 'import nftables, os; assert os.path.exists(os.path.join(os.path.dirname(nftables.__file__), "schema.json"))'
	]])
	return true
end
