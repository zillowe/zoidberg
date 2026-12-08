local version = ZOI.VERSION or "2.0.26"
-- Asciidoctor releases are not signed. The hash matches Gentoo's Manifest
-- (Arch Linux builds from the git tag instead).
local sha512 = "5e42079374fb1767dd0fd6767fd1e718d2c1c673e131ef1ae401c7b17e5b413168de3b25889eda35d2021ded55855b83b78f6110729e1a7765f757b37bbf5858"

metadata({
	name = "asciidoctor",
	repo = "core",
	version = version,
	revision = "1",
	description = "An implementation of AsciiDoc in Ruby",
	website = "https://asciidoctor.org",
	git = "https://github.com/asciidoctor/asciidoctor",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Asciidoctor Project",
		website = "https://asciidoctor.org",
	},
	bins = { "asciidoctor" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "asciidoctor" },
		hints = { dnf = "rubygem-asciidoctor", pacman = "asciidoctor" },
	},
	tags = { "ruby", "cli", "documentation", "markup" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/ruby",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/ruby",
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
			"https://github.com/asciidoctor/asciidoctor/archive/v$VER.tar.gz" \
			-o "asciidoctor-$VER.tar.gz"
		echo "$SHA512  asciidoctor-$VER.tar.gz" | sha512sum -c -
		tar -xf "asciidoctor-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "asciidoctor-$VER"
		gem build --verbose asciidoctor.gemspec
	]],
		opts
	)
end

function package()
	-- Installed into the system gem directory, as Arch Linux does, with its
	-- ri documentation and without the downloaded .gem cache.
	cmd(
		[[
		cd "asciidoctor-$VER"
		gemdir="$(gem env gemdir)"
		gem install \
			--local \
			--verbose \
			--ignore-dependencies \
			--no-user-install \
			--install-dir "$ROOT$gemdir" \
			--bindir "$ROOT/usr/bin" \
			"asciidoctor-$VER.gem"
		rm -rf "$ROOT$gemdir/cache"
		install -D -m644 "$ROOT$gemdir/gems/asciidoctor-$VER/man/asciidoctor.1" \
			"$ROOT/usr/share/man/man1/asciidoctor.1"
		install -D -m644 -t "$ROOT/usr/share/doc/asciidoctor" ./*.adoc
	]],
		opts
	)
	zlicense("asciidoctor-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		GEM_PATH="$ROOT$(gem env gemdir)" "$ROOT/usr/bin/asciidoctor" --version | grep -F "Asciidoctor $VER"
		echo 'Hello *world*' |
			GEM_PATH="$ROOT$(gem env gemdir)" "$ROOT/usr/bin/asciidoctor" -s -o - - |
			grep -F "<strong>world</strong>"
	]],
		opts
	)
	return true
end
