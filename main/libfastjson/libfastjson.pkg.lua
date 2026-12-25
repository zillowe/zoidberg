local version = ZOI.VERSION or "1.2609.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball, unsigned. The sha512 matches Fedora's sources,
-- the sha256 is the one published with the release.
local sha512 =
	"c6057ab53e7168456c0e568855e66ef4f295b1f454da97447575ceb5cb5acf51b9c2665e81666c8c6e6041d9ad6cf4ccc69c6960b874c6aaac48076eb350d76d"
local sha256 = "7cd6f78c1c07f4140f6976a9a0e0048bcaa7292329c6ac2c0e070383d83d8edd"

-- rsyslog's fast fork of json-c, with names of its own, so both can be
-- installed. Upstream's tests run.

metadata({
	name = "libfastjson",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fast JSON library used by rsyslog",
	website = "https://github.com/rsyslog/libfastjson",
	git = "https://github.com/rsyslog/libfastjson",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Rainer Gerhards and the json-c authors",
		website = "https://www.rsyslog.com/",
	},
	provides = { "libfastjson.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libfastjson.so.4" },
		hints = { dnf = "libfastjson", apt = "libfastjson4" },
	},
	tags = { "c", "library", "json", "logging" },
	sources = {
		{
			url = "https://github.com/rsyslog/libfastjson/releases/download/v"
				.. version
				.. "/libfastjson-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
			sha256 = sha256,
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
					"zoi:@core/pkgconf",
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

local src = "libfastjson-" .. version

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	autotools.check(src)
	sh.run([[
		test -e "$ROOT/usr/lib/libfastjson.so.4"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libfastjson
	]])
	return true
end
