local version = ZOI.VERSION or "0.8.8"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Upstream publishes no release tarball of its own, so this is GitHub's
-- archive of the v0.8.8 tag, as Alpine Linux builds it; the hash matches
-- Alpine's APKBUILD. Upstream signs nothing.
local sha512 =
	"08202f5eca45cab970a6a0718f526e7d89716224a76116e316a574dc0f98cad5eb496fe929b40b2bc737f03555f9a4ed7eb7cbeb3333c88e11e6fc050a49b1e0"

-- Arch Linux has no libeconf (it is in the AUR); built as Alpine Linux
-- builds it, without the static library. Linux-PAM and util-linux can read
-- their vendor configuration (/usr/etc) through it.

metadata({
	name = "libeconf",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Enhanced config file parser, merging vendor and admin configuration",
	website = "https://github.com/openSUSE/libeconf",
	git = "https://github.com/openSUSE/libeconf",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "SUSE LLC and the libeconf contributors",
		website = "https://github.com/openSUSE/libeconf",
	},
	bins = { "econftool" },
	provides = { "libeconf.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libeconf.so.0" },
		hints = { dnf = "libeconf", apt = "libeconf0" },
	},
	tags = { "c", "library", "configuration", "parser" },
	sources = {
		{
			url = "https://github.com/openSUSE/libeconf/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "libeconf-" .. version .. ".tar.gz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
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

local src = "libeconf-" .. version

function build()
	meson.setup(src, "build", { "-Ddefault_library=shared" })
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (merging, parsing and writing configuration files),
	-- then econftool reading a vendor file with an admin drop-in.
	-- The econftool scripts look for their data relative to the build tree
	-- unless told where it is.
	sh.run(
		[[
		export ECONFTOOL_TEST_DATA_DIR="$PWD/$SRC/tests/tst-econftool-data"
		test -d "$ECONFTOOL_TEST_DATA_DIR"
		meson test -C build --print-errorlogs
	]],
		{ SRC = src }
	)
	sh.run([[
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libeconf
		w="$(mktemp -d "$PWD/econf-test.XXXXXX")"
		mkdir -p "$w/usr/etc" "$w/etc/zoi.conf.d"
		printf '[main]\nkey = vendor\nother = kept\n' > "$w/usr/etc/zoi.conf"
		printf '[main]\nkey = admin\n' > "$w/etc/zoi.conf.d/10-admin.conf"
		out="$(LD_LIBRARY_PATH="$ROOT/usr/lib" ECONFTOOL_ROOT="$w" "$ROOT/usr/bin/econftool" show zoi.conf)"
		printf '%s\n' "$out"
		printf '%s\n' "$out" | grep -q 'admin'
		printf '%s\n' "$out" | grep -q 'kept'
		rm -rf "$w"
	]])
	return true
end
