local version = ZOI.VERSION or "3.6.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds; the hash
-- matches Fedora's sources file (sha512), and its sha256 Arch Linux's
-- PKGBUILD. Upstream does not sign it.
local sha512 =
	"fff3995ce8608bdaed5f4f1352ae4f1f882de58663b932c598d6168df421e4dbf907ec0f8caebb1e56490a71ca11105726f291b475816dd53e705bc53121969f"

-- The Sass compiler command, on libsass: GTK, libadwaita, gnome-shell and
-- the GTK themes compile their SCSS stylesheets with it at build time.
-- Built as Arch Linux's sassc (autotools).

metadata({
	name = "sassc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C implementation of the Sass CSS preprocessor",
	website = "https://github.com/sass/sassc",
	git = "https://github.com/sass/sassc",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hampton Catlin, Marcel Greter and the SassC contributors",
		website = "https://github.com/sass/sassc",
	},
	bins = { "sassc" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "sassc" },
		hints = { dnf = "sassc", pacman = "sassc", apt = "sassc" },
	},
	tags = { "c", "css", "sass", "compiler", "build-tool" },
	sources = {
		{
			url = "https://github.com/sass/sassc/archive/" .. version .. "/sassc-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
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
					"zoi:@main/libsass:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@main/libsass",
		},
	},
})

local src = "sassc-" .. version

function prepare()
	sh.run([[cd "$SRC" && SASSC_VERSION="$VER" autoreconf -fi]], { SRC = src, VER = version })
end

function build()
	sh.run([[cd "$SRC" && SASSC_VERSION="$VER" ./configure --prefix=/usr]], { SRC = src, VER = version })
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged command compiles a stylesheet with a variable, a mixin and
	-- a nested rule, from a file and from standard input.
	sh.run([[
		sassc="$ROOT/usr/bin/sassc"
		"$sassc" --version | grep -q "sassc: $VER"
		printf '%s\n' '$c: #123456;' '@mixin m { margin: 0; }' 'a { b { color: $c; @include m; } }' > t.scss
		"$sassc" -t compressed t.scss t.css
		grep -qF 'a b{color:#123456;margin:0}' t.css
		printf 'x { y: 1px + 2px; }' | "$sassc" -s -t compressed | grep -qF 'x{y:3px}'
	]], { VER = version })
	return true
end
