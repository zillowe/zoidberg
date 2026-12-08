local version = ZOI.VERSION or "0.2.7"
-- LibYAML releases are not signed. The hash matches Gentoo's Manifest and
-- Alpine Linux's APKBUILD.
local sha512 = "788f2fa2b98b1903f8395318e7de87136b65a4d51a70f5c9e9a16b3d81247cd24191ac8fd98f6dafb53bb40aa3b865f5278c7d40a838180f9cc0c4bdf10f92d9"

metadata({
	name = "libyaml",
	repo = "core",
	version = version,
	revision = "1",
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/yaml/libyaml/releases/download/$VER/yaml-$VER.tar.gz" \
			-o "yaml-$VER.tar.gz"
		echo "$SHA512  yaml-$VER.tar.gz" | sha512sum -c -
		tar -xf "yaml-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "yaml-$VER"
		./configure --prefix=/usr --disable-static
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "yaml-$VER"
		make DESTDIR="$ROOT" install
		rm -f "$ROOT"/usr/lib/*.la
	]],
		opts
	)
	zlicense("yaml-" .. version .. "/License")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/include/yaml.h"
		test -e "$ROOT/usr/lib/libyaml.so"
		test -f "$ROOT/usr/lib/pkgconfig/yaml-0.1.pc"
	]],
		opts
	)
	return true
end
