local version = ZOI.VERSION or "0.23.3"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"536abf5c713e879daf49a78813d39637c78de1cebb93be841adc0a733fc3fd708dad03acac4a5cf8d3bfd06ab2b6bf3e9b0cb7881367de1c471c4c49dab28465"
-- Release signing key (Tim Rühsen), from upstream's published keys.
local signing_key = "1CB27DBC98614B2D5841646D08302DB6A2670428"

-- As Arch Linux builds it (libidn2 for both the built-in and runtime
-- lookups, the manual page made with xsltproc, the gtk-doc API reference),
-- with upstream's tests, against the system public suffix list
-- (@main/publicsuffix-list): the built-in list is made from it, and the
-- library and psl read it at run time (psl_latest()), so list updates
-- reach them without a rebuild.

metadata({
	name = "libpsl",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Public Suffix List library",
	website = "https://github.com/rockdaboot/libpsl",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tim Rühsen",
		website = "https://github.com/rockdaboot",
	},
	bins = { "psl" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libpsl.so.5" },
		hints = { dnf = "libpsl", pacman = "libpsl" },
	},
	tags = { "c", "library", "dns", "networking" },
	sources = {
		{
			url = "https://github.com/rockdaboot/libpsl/releases/download/" .. version .. "/libpsl-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The manual page (xsltproc and the DocBook stylesheets).
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					-- The API reference.
					"zoi:@core/gtk-doc",
					"zoi:@core/libidn2",
					"zoi:@core/libunistring",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/python",
					"zoi:@main/publicsuffix-list",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libidn2",
			"zoi:@core/libunistring",
			"zoi:@main/publicsuffix-list",
		},
	},
})

local src = "libpsl-" .. version

function build()
	autotools.configure(src, {
		"--disable-static",
		"--enable-man",
		"--enable-gtk-doc",
		"--enable-builtin",
		"--enable-runtime=libidn2",
		"--with-psl-distfile=/usr/share/publicsuffix/effective_tld_names.dat",
		"--with-psl-file=/usr/share/publicsuffix/effective_tld_names.dat",
		"--with-psl-testfile=/usr/share/publicsuffix/test_psl.txt",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (the list's own test vectors), as Arch Linux runs
	-- them; then the staged psl tool on public suffixes and registrable
	-- domains.
	autotools.check(src)
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		p="$ROOT/usr/bin/psl"
		"$p" --version | grep -qF "$VER"
		"$p" co.uk | grep -qx 'co.uk: 1'
		"$p" example.co.uk | grep -qx 'example.co.uk: 0'
		"$p" --print-reg-domain www.example.co.uk | grep -qx 'www.example.co.uk: example.co.uk'
		"$p" --print-info | grep -qx 'dist filename: /usr/share/publicsuffix/effective_tld_names.dat'
		ls "$ROOT"/usr/share/man/man1/psl.1* >/dev/null
		test -s "$ROOT/usr/share/gtk-doc/html/libpsl/index.html"
	]],
		{ VER = version }
	)
	return true
end
