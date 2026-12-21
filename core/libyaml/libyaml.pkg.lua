local version = ZOI.VERSION or "0.2.7"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- LibYAML releases are not signed. The hash matches Gentoo's Manifest and
-- Alpine Linux's APKBUILD.
local sha512 =
	"788f2fa2b98b1903f8395318e7de87136b65a4d51a70f5c9e9a16b3d81247cd24191ac8fd98f6dafb53bb40aa3b865f5278c7d40a838180f9cc0c4bdf10f92d9"

-- As Arch Linux builds it (0.2.5 there). Arch runs no tests; test() runs
-- upstream's make check.
metadata({
	name = "libyaml",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "YAML 1.1 library",
	website = "https://pyyaml.org/wiki/LibYAML",
	git = "https://github.com/yaml/libyaml",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The LibYAML authors",
		website = "https://github.com/yaml/libyaml",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libyaml-0.so.2" },
		hints = { dnf = "libyaml", pacman = "libyaml" },
	},
	provides = { "libyaml.so" },
	tags = { "c", "library", "yaml", "parser" },
	sources = {
		{
			url = "https://github.com/yaml/libyaml/releases/download/" .. version .. "/yaml-" .. version .. ".tar.gz",
			sha512 = sha512,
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

local src = "yaml-" .. version

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
	zlicense(src .. "/License")
end

function test()
	-- Upstream's tests (reader, emitter and the API); then a program built
	-- against the staged library parses a document and counts its scalars.
	autotools.check(src)
	sh.run([[
		test -f "$ROOT/usr/lib/pkgconfig/yaml-0.1.pc"
		w="$(mktemp -d "$PWD/libyaml-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <string.h>
#include <yaml.h>
int main(void)
{
	const char *doc = "name: zoi\nlist: [a, b]\n";
	yaml_parser_t p;
	yaml_event_t e;
	int scalars = 0, done = 0;
	yaml_parser_initialize(&p);
	yaml_parser_set_input_string(&p, (const unsigned char *)doc, strlen(doc));
	while (!done) {
		if (!yaml_parser_parse(&p, &e))
			return 1;
		scalars += e.type == YAML_SCALAR_EVENT;
		done = e.type == YAML_STREAM_END_EVENT;
		yaml_event_delete(&e);
	}
	yaml_parser_delete(&p);
	return scalars == 5 ? 0 : 2;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lyaml
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
