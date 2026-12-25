local version = ZOI.VERSION or "0.9.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Alpine Linux's APKBUILD and Fedora's sources file (sha512). Upstream
-- signs nothing (Arch Linux builds the git tag).
local sha512 =
	"71f01fdbfa8a3675bdd6697929bb8ee85672befa5ed815ef30813987c2f75f8ef0959e70d1b17d02ccadabc967f1dfd5b7f46a10a83fca7b1a9ed7455c52e344"

-- A complete YAML 1.2 parser and emitter, used by AppStream
-- (@main/appstream) for its YAML metadata, with fy-tool. Built from the
-- release tarball with its GNU build system, as Alpine Linux builds it
-- (Arch Linux builds the git tag with CMake), with the upstream commit
-- Arch Linux applies (patches/0001: C11 atomics detection for C++
-- programs including the headers) and the two upstream commits that keep
-- "none required" out of the pkg-config file's libraries (patches/0002,
-- 0003; the configure script is regenerated). Upstream's tests run in
-- test(). Split into main (the library and fy-tool) and dev (headers, .so
-- link and pkg-config file).

metadata({
	name = "libfyaml",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fully feature complete YAML parser and emitter",
	website = "https://pantoniou.github.io/libfyaml/",
	git = "https://github.com/pantoniou/libfyaml",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pantelis Antoniou",
		website = "https://github.com/pantoniou/libfyaml",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "fy-tool", "fy-dump", "fy-filter", "fy-join", "fy-testsuite", "fy-ypath", "fy-compose" },
		dev = {},
	},
	sub_provides = {
		main = { "libfyaml.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libfyaml.so.0" },
			hints = { dnf = "libfyaml", pacman = "libfyaml", apt = "libfyaml0" },
		},
	},
	tags = { "c", "library", "yaml", "parser" },
	sources = {
		{
			url = "https://github.com/pantoniou/libfyaml/releases/download/v"
				.. version
				.. "/libfyaml-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
		{ path = "patches/0001-Fix-C11-atomics-detection-and-buggy-macros-for-C++.patch" },
		{ path = "patches/0002-build-dont-output-none-required-to-LIBM.patch" },
		{ path = "patches/0003-configure.ac-Fix-stray-fi.patch" },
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
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- The test suite (check, and libyaml to compare against,
					-- as Arch Linux's makedepends).
					"zoi:@core/bash",
					"zoi:@core/check",
					"zoi:@core/libyaml",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libfyaml",
				},
			},
		},
	},
})

local src = "libfyaml-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libfyaml.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in ../0001-*.patch ../0002-*.patch ../0003-*.patch; do
				patch -Np1 -i "$p"
			done
			autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- The tests use internal functions, so they link the static library
		-- (which is not packaged). --disable-network leaves out the suites
		-- that are cloned from GitHub.
		autotools.configure(src, { "--enable-static", "--disable-network" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la", "usr/lib/*.a" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the staged fy-tool round-trips a document.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			printf 'a: [1, 2]\nb: {c: zoi}\n' > fy-test.yaml
			"$ROOT/usr/bin/fy-tool" --dump fy-test.yaml | grep -q 'c: zoi'
			"$ROOT/usr/bin/fy-tool" --version | grep -F "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libfyaml.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libfyaml)" = "$VER"
			if pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --libs --static libfyaml | grep -q 'none'; then
				exit 1
			fi
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
