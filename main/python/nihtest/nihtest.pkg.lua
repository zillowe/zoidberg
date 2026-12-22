local version = ZOI.VERSION or "1.12.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). Upstream signs nothing.
local sha512 =
	"a7290aad7f2c6d459894efa722b4225b31740feb20393d3eb0cfec8d28aa4b6d9b9955694b7247a54b176568432e7d36b5e3dcc0063df0762312385fb6987a3f"

-- nihtest, the test runner for command line programs written by libzip's
-- authors (Arch Linux does not package it), built as Alpine Linux does: the
-- Python module and the nihtest command, with the manual pages. Upstream's
-- own tests create a virtual environment with pip; test() runs a test case
-- with the staged tool instead. @main/libzip runs its regression tests
-- with it.

metadata({
	name = "nihtest",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Testing tool for command line utilities",
	website = "https://github.com/nih-at/nihtest",
	git = "https://github.com/nih-at/nihtest",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dieter Baron and Thomas Klausner",
		website = "https://nih.at/",
	},
	bins = { "nihtest" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "cli", "testing" },
	sources = {
		{
			url = "https://github.com/nih-at/nihtest/releases/download/v" .. version .. "/nihtest-" .. version .. ".tar.gz",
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
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "nihtest-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	-- The manual pages, as Alpine Linux installs them.
	sh.run(
		[[
		install -Dm644 "$SRC/manpages/nihtest.man" "$ROOT/usr/share/man/man1/nihtest.1"
		install -Dm644 "$SRC/manpages/nihtest-case.man" "$ROOT/usr/share/man/man5/nihtest-case.5"
		install -Dm644 "$SRC/manpages/nihtest.conf.man" "$ROOT/usr/share/man/man5/nihtest.conf.5"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- A passing and a failing case for a small script, run by the staged
	-- nihtest.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		w="$(mktemp -d "$PWD/nihtest-test.XXXXXX")"
		cd "$w"
		printf '#!/bin/sh\necho "$@"\n' > greet
		chmod +x greet
		printf '[settings]\ndefault-program = greet\nprogram-directories = %s\n' "$w" > nihtest.conf
		printf 'description echo prints its argument\narguments zoi\nstdout\nzoi\nend-of-inline-data\n' > ok.test
		printf 'description wrong output\narguments zoi\nstdout\nnot-zoi\nend-of-inline-data\n' > bad.test
		export PYTHONPATH="$site"
		"$ROOT/usr/bin/nihtest" --version | grep -qF "$VER"
		"$ROOT/usr/bin/nihtest" ok.test
		if "$ROOT/usr/bin/nihtest" bad.test; then exit 1; fi
		cd - >/dev/null
		rm -rf "$w"
	]=],
		{ VER = version }
	)
	return true
end
