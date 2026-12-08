local version = ZOI.VERSION or "10.2.1"
-- asciidoc releases are not signed. The hash matches Gentoo's Manifest and
-- Alpine Linux's APKBUILD.
local sha512 = "02d064aab8dfb05af4ae49a7c7bd1381156c6c90f95b2494218c80f01c39987cb971d68c533b5519abade77be9832b3fab653d8ae2ca7bb682c5bb720612839f"

metadata({
	name = "asciidoc",
	repo = "core",
	version = version,
	revision = "1",
	description = "Text document format for short documents, articles, books and UNIX man pages",
	website = "https://asciidoc.org/",
	git = "https://github.com/asciidoc-py/asciidoc-py",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The asciidoc-py authors",
		website = "https://github.com/asciidoc-py/asciidoc-py",
	},
	bins = { "a2x", "asciidoc" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "asciidoc" },
		hints = { dnf = "asciidoc", pacman = "asciidoc" },
	},
	tags = { "python", "cli", "documentation", "markup" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/curl",
					"zoi:@core/docbook-xml",
					"zoi:@core/docbook-xsl",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/make",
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
			"zoi:@core/docbook-xsl",
			"zoi:@core/libxslt",
			"zoi:@core/python",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- As Arch Linux: build a wheel and install it with installer, instead of
	-- pip.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/asciidoc-py/asciidoc-py/releases/download/$VER/asciidoc-$VER.tar.gz" \
			-o "asciidoc-$VER.tar.gz"
		echo "$SHA512  asciidoc-$VER.tar.gz" | sha512sum -c -
		tar -xf "asciidoc-$VER.tar.gz"
		cd "asciidoc-$VER"
		sed -i \
			-e '/^build: /a \\tpython3 -m build -wn' \
			-e '/pip install/{s#pip install --root#installer -d#;s#\.$#dist/*.whl#}' \
			Makefile.in
		autoconf
	]],
		opts
	)
end

function build()
	-- The man pages are made with asciidoc's own a2x (DocBook XSL).
	cmd(
		[[
		cd "asciidoc-$VER"
		./configure --docdir /usr/share/doc/asciidoc --prefix /usr
		make build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "asciidoc-$VER"
		make DESTDIR="$ROOT" install
		make DESTDIR="$ROOT" docs
		install -D -m644 -t "$ROOT/usr/share/man/man1/" doc/*.1
		platlib="$(python -c 'import sysconfig; print(sysconfig.get_paths()["platlib"])')"
		install -D -m644 -t "$ROOT$platlib/asciidoc/" asciidoc/api.py
	]],
		opts
	)
	zlicense("asciidoc-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		echo 'Hello *world*' |
			PYTHONPATH="$site" "$ROOT/usr/bin/asciidoc" -s -o - - |
			grep -F "<strong>world</strong>"
		test -f "$ROOT/usr/share/man/man1/asciidoc.1"
	]],
		opts
	)
	return true
end
