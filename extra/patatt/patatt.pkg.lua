local version = ZOI.VERSION or "0.8.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- kernel.org's release tarball, checked against its signature (of the
-- uncompressed tar).
local sha512 =
	"d15c96c05cfb6cfea62dbc5daef03f17d7086f4229e0d40bb838a2a0ca7994495b34ee332d32abd286900b817c0808ceb5b735160cc8805adb68af382b4c77b5"
-- Konstantin Ryabitsev, whom Arch Linux lists too.
local signing_key = "DE0E66E32F1FDD0902666B96E63EDCA9329DD07E"

-- patatt, which signs patches sent by email and checks those signatures, as
-- Arch Linux builds it. b4 (@extra/b4) attests patches with it.

metadata({
	name = "patatt",
	repo = "extra",
	version = version,
	revision = "1",
	description = "Cryptographic attestation for patches sent by email",
	website = "https://git.kernel.org/pub/scm/utils/patatt/patatt.git/about/",
	git = "https://git.kernel.org/pub/scm/utils/patatt/patatt.git",
	license = "MIT-0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Konstantin Ryabitsev",
		website = "https://git.kernel.org/pub/scm/utils/patatt/patatt.git/about/",
	},
	bins = { "patatt" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "patatt" },
		hints = { dnf = "patatt", pacman = "patatt", apt = "patatt" },
	},
	tags = { "python", "git", "email", "patches", "crypto" },
	sources = {
		{
			url = "https://cdn.kernel.org/pub/software/devel/patatt/patatt-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = { "https://cdn.kernel.org/pub/software/devel/patatt/patatt-" .. version .. ".tar.sign" },
			sig_decompressed = true,
			keys = { signing_key },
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
			"zoi:@core/gnupg",
			"zoi:@core/openssh",
			"zoi:@core/python/pytest",
			"zoi:@main/python/pynacl",
		},
	},
	runtime = {
		required = {
			"zoi:@core/git",
			"zoi:@core/python",
			"zoi:@main/python/pynacl",
		},
		optional = {
			"zoi:@core/gnupg: OpenPGP signatures",
			"zoi:@core/openssh: SSH signatures",
		},
	},
})

local src = "patatt-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, on the staged package.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		(cd "$SRC" && rm -rf src && PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider tests)
		PYTHONPATH="$site" python3 -P "$ROOT/usr/bin/patatt" --help >/dev/null
		PYTHONPATH="$site" python3 -P -c 'import patatt, sys; assert patatt.__VERSION__ == sys.argv[1]' "$VER"
		test -f "$ROOT/usr/share/man/man5/patatt.5"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
