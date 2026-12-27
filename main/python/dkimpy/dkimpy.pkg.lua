local version = ZOI.VERSION or "1.1.8"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash was checked against PyPI's published sha256.
local sha512 =
	"c8a53c01ab329e40ac66c1c77e40f104871fb9f52058a530d08b26599c20cd960f0f4b6a1e4be8e173332634ed0b10e0bf0711285a8eefa40ec5cfdbed74e12e"

-- dkimpy, DKIM and ARC email signing and verification, as Arch Linux's
-- python-dkim. b4 (@extra/b4) checks patches' DKIM signatures with it.

metadata({
	name = "dkimpy",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "DKIM and ARC email signing and verification for Python",
	website = "https://launchpad.net/dkimpy",
	git = "https://git.launchpad.net/dkimpy",
	license = "Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Scott Kitterman, Greg Hewgill and the dkimpy contributors",
		website = "https://launchpad.net/dkimpy",
	},
	bins = { "arcsign", "arcverify", "dkimsign", "dkimverify", "dknewkey" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "dkimverify" },
		hints = { dnf = "python3-dkimpy", pacman = "python-dkim", apt = "python3-dkim" },
	},
	tags = { "python", "library", "email", "dkim", "crypto" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/d/dkimpy/dkimpy-" .. version .. ".tar.gz",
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
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@main/python/dnspython",
			"zoi:@main/python/pynacl",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@main/python/dnspython",
		},
		optional = {
			"zoi:@main/python/pynacl: Ed25519 signatures",
		},
	},
})

local src = "dkimpy-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests, which bring their own DNS answers. The ARC tests
	-- need authres, which is not packaged.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		# The wheel leaves them out: a copy of the staged module gets them.
		rm -rf dkim-test
		mkdir dkim-test
		cp -r "$site/dkim" dkim-test/
		cp -r "$SRC/dkim/tests" dkim-test/dkim/
		cd dkim-test
		for t in canonicalization crypto dkim dkim_ed25519 dkim_generate dkim_rsavariants dkim_tlsrpt dnsplug util; do
			PYTHONPATH="$PWD:$site" python3 -P -m unittest "dkim.tests.test_$t"
		done
		PYTHONPATH="$site" python3 -P -c 'import sys; from importlib.metadata import version; assert version("dkimpy") == sys.argv[1]' "$VER"
		test -f "$ROOT/usr/share/man/man1/dkimverify.1"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
