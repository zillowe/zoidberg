local version = ZOI.VERSION or "2.0.26"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Asciidoctor releases are not signed. The hash matches Gentoo's Manifest
-- (Arch Linux builds from the git tag instead).
local sha512 =
	"5e42079374fb1767dd0fd6767fd1e718d2c1c673e131ef1ae401c7b17e5b413168de3b25889eda35d2021ded55855b83b78f6110729e1a7765f757b37bbf5858"

-- As Arch Linux builds it (a gem built and installed into the system gem
-- directory, without its vendored files), split as Rocky Linux splits
-- rubygem-asciidoctor:
--   main: asciidoctor, the gem and the man page
--   docs: the gem's ri documentation and the READMEs (Rocky's
--         rubygem-asciidoctor-doc)
-- Upstream's tests run as Arch Linux runs them (rake test, with its check
-- dependencies: CodeRay, Concurrent Ruby, Erubi, Haml, Nokogiri, Rouge,
-- Slim and Tilt; minitest and rake are Ruby's bundled gems), without the
-- two tests that need open-uri-cached (not packaged, as in Arch Linux).
-- Arch's cucumber dependency is for the separate `rake features`, not run
-- (as Arch Linux). The installed program is checked too.

metadata({
	name = "asciidoctor",
	repo = "core",
	version = version,
	revision = "4",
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
	sub_packages = { "main", "docs" },
	-- docs was called doc before.
	sub_replaces = {
		docs = { "@core/asciidoctor:doc" },
	},
	main_subs = { "main" },
	sub_bins = {
		main = { "asciidoctor" },
		docs = {},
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
			commands = { "asciidoctor" },
			hints = { dnf = "rubygem-asciidoctor", pacman = "asciidoctor", apt = "asciidoctor" },
		},
	},
	tags = { "ruby", "cli", "documentation", "markup" },
	sources = {
		{
			url = "https://github.com/asciidoctor/asciidoctor/archive/v" .. version .. ".tar.gz",
			name = "asciidoctor-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/ruby",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/ruby",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			"zoi:@core/ruby/coderay",
			"zoi:@core/ruby/concurrent-ruby",
			"zoi:@core/ruby/erubi",
			"zoi:@core/ruby/haml",
			"zoi:@core/ruby/nokogiri",
			"zoi:@core/ruby/rouge",
			"zoi:@core/ruby/slim",
			"zoi:@core/ruby/tilt",
		},
	},
})

local src = "asciidoctor-" .. version

function build()
	once.run("built", function()
		-- As Rocky Linux: the interpreter named in the script's first line.
		sh.run(
			[[
			cd "$SRC"
			sed -i -e 's|#!/usr/bin/env ruby|#!/usr/bin/ruby|' bin/asciidoctor
			gem build --verbose asciidoctor.gemspec
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed into the system gem directory, as Arch Linux does: with its
	-- ri documentation, without the .gem cache and the vendored files.
	sh.run(
		[[
		cd "$SRC"
		gemdir="$(gem env gemdir)"
		gem install \
			--local \
			--verbose \
			--ignore-dependencies \
			--no-user-install \
			--install-dir "$ROOT$gemdir" \
			--bindir "$ROOT/usr/bin" \
			"asciidoctor-$VER.gem"
		# RDoc 6.9 and later no longer document a gem as it is installed
		# with Ruby's own copy of RDoc.
		ri="$ROOT$gemdir/doc/asciidoctor-$VER/ri"
		if [ -z "$(find "$ri" -name '*.ri' 2>/dev/null)" ]; then
			rm -rf "$ri"
			mkdir -p "$(dirname "$ri")"
			(cd "$ROOT$gemdir/gems/asciidoctor-$VER" && rdoc --quiet --ri --op "$ri" lib)
		fi
		rm -rf "$ROOT$gemdir/cache" "$ROOT$gemdir/gems/asciidoctor-$VER/vendor" \
			"$ROOT$gemdir/doc/asciidoctor-$VER/ri/ext"
		install -Dm644 "$ROOT$gemdir/gems/asciidoctor-$VER/man/asciidoctor.1" \
			"$ROOT/usr/share/man/man1/asciidoctor.1"
		install -Dm644 -t "$ROOT/usr/share/doc/asciidoctor" ./*.adoc
		# The documentation is docs'; the rest is main's.
		docs="usr/share/doc/asciidoctor ${gemdir#/}/doc"
		if [ "$SUB" = docs ]; then
			keep="$(mktemp -d)"
			for d in $docs; do
				mkdir -p "$keep/$(dirname "$d")"
				mv "$ROOT/$d" "$keep/$d"
			done
			find "$ROOT" -mindepth 1 -maxdepth 1 -exec rm -r {} +
			cp -a "$keep"/. "$ROOT"/
			rm -r "$keep"
		else
			for d in $docs; do
				rm -r "${ROOT:?}/$d"
			done
		fi
	]],
		{ SRC = src, VER = version, SUB = sub }
	)

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[find "$ROOT" -path '*/ri/*' -name '*.ri' | grep -q .]])
		return true
	end
	sh.run(
		[[
		# The staged gem, and the system's gems (Ruby's bundled ones and
		# the test dependencies).
		gemdir="$(gem env gemdir)"
		export GEM_PATH="$ROOT$gemdir:$(gem env gempath)"
		# Upstream's tests, as Arch Linux's check(), without the two that
		# need open-uri-cached.
		(cd "$SRC" && rake test \
			TESTOPTS="--exclude='/test_should_cache_remote_SVG_when_allow_uri_read_cache_uri_and_inline_option_are_set|test_should_cache_remote_image_when_allow_uri_read_cache_uri_and_data_uri_are_set/'")
		head -1 "$ROOT/usr/bin/asciidoctor" | grep -qx '#!/usr/bin/ruby'
		"$ROOT/usr/bin/asciidoctor" --version | grep -F "Asciidoctor $VER"
		echo 'Hello *world*' | "$ROOT/usr/bin/asciidoctor" -s -o - - | grep -F "<strong>world</strong>"
		# A man page, as projects build theirs with it.
		printf '= hello(1)\n:doctype: manpage\n\n== NAME\n\nhello - greets\n' |
			"$ROOT/usr/bin/asciidoctor" -b manpage -o - - | grep -F '.TH "HELLO" "1"'
	]],
		{ SRC = src, VER = version }
	)
	return true
end
