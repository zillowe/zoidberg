local version = ZOI.VERSION or "2.9.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash matches Gentoo's Manifest. PyPI sdists are not
-- PGP-signed.
local sha512 =
	"97ebe0c10c558ff8495217c1e79743451ad0b28468adafd7e01ed0ba1491eb492ac50515337ed6b745d1600c380faf12bdf7f4fd713c3e942d2e82c8d5d74346"

-- dnspython, a DNS toolkit for Python, as Arch Linux builds it. dkimpy
-- (@main/python/dkimpy) looks up DKIM keys with it.

metadata({
	name = "dnspython",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "DNS toolkit for Python",
	website = "https://www.dnspython.org/",
	git = "https://github.com/rthalley/dnspython",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Bob Halley and the dnspython contributors",
		website = "https://www.dnspython.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "python3-dns", pacman = "python-dnspython", apt = "python3-dnspython" },
	},
	tags = { "python", "library", "dns", "networking" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/d/dnspython/dnspython-" .. version .. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@main/uv:build",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/idna",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
		optional = {
			"zoi:@core/python/cryptography: DNSSEC",
			"zoi:@core/python/idna: IDNA 2008 names",
		},
	},
})

local src = "dnspython-" .. version

function build()
	-- Upstream pins a range of uv_build versions.
	python.build(src, { skip_dependency_check = true })
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests of names, records, messages and zones: the others
	-- ask DNS servers on the internet. Then a message to and from its wire
	-- format.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		(cd "$SRC" && PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider \
			tests/test_name.py tests/test_rdata.py tests/test_message.py tests/test_zone.py)
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
import dns.message, dns.version
assert dns.version.version == sys.argv[1], dns.version.version
q = dns.message.make_query("zillowe.example.", "TXT")
assert dns.message.from_wire(q.to_wire()) == q
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
