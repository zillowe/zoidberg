local version = ZOI.VERSION or "0.10.1"
local sh = REQUIRE("sh")
local sha256 = "4eeb0185c0fbfa889efed923b5b50e949cd869e7d82ac74138acd0c9c7165ec0"
-- Gems on RubyGems.org are not signed. The sha256 is the one RubyGems.org
-- publishes for the gem.

-- As Arch Linux's ruby-ronn-ng installs it: the gem installed into Ruby's
-- system gem directory, without the build's leftovers (objects, sources,
-- logs) or the gem cache. Built from the gem RubyGems.org publishes (Arch
-- Linux builds upstream's tag archive and its gemspec); its documentation
-- (ri) is not generated.
-- With its manual pages and bash completion, as Arch Linux installs
-- them. Arch Linux also lists rdiscount, which ronn-ng no longer uses (its
-- gem specification lists kramdown); it is left out. Upstream's tests are
-- not in the gem and need sinatra and rack; test() renders a page.

metadata({
	name = "ronn-ng",
	repo = "core/ruby",
	version = version,
	revision = "1",
	description = "Builds manuals: converts Markdown to roff man pages and HTML",
	website = "https://github.com/apjanke/ronn-ng",
	git = "https://github.com/apjanke/ronn-ng",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ryan Tomayko and Andrew Janke",
		website = "https://github.com/apjanke/ronn-ng",
	},
	bins = { "ronn" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "rubygem-ronn-ng", pacman = "ruby-ronn-ng", apt = "ruby-ronn" },
	},
	tags = { "ruby", "cli", "documentation", "markdown", "man" },
	sources = {
		{
			url = "https://rubygems.org/downloads/ronn-ng-" .. version .. ".gem",
			sha256 = sha256,
			extract = false,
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
		required = {
			"zoi:@core/ruby",
			"zoi:@core/ruby/kramdown",
			"zoi:@core/ruby/kramdown-parser-gfm",
			"zoi:@core/ruby/mustache",
			"zoi:@core/ruby/nokogiri",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/ruby/kramdown",
			"zoi:@core/ruby/kramdown-parser-gfm",
			"zoi:@core/ruby/mustache",
			"zoi:@core/ruby/nokogiri",
		},
	},
})

local gem = "ronn-ng-" .. version

function build()
	-- The gem's files (for the license), and the gem installed into a
	-- staging tree as Arch Linux installs it.
	sh.run(
		[[
		gem unpack "$GEM.gem"
		gemdir="$(gem env gemdir)"
		gem install --local --verbose --ignore-dependencies --no-user-install \
			--no-document --install-dir "inst$gemdir" --bindir inst/usr/bin \
			"$GEM.gem"
		rm -rf "inst$gemdir/cache"
		# mustache 1.1.3 has a list of template directories, not one, and
		# without this every HTML page fails.
		f="inst$gemdir/gems/$GEM/lib/ronn/template.rb"
		grep -qF 'style_path + [Template.template_path]' "$f"
		sed -i 's/style_path + \[Template\.template_path\]/style_path + Array(Template.template_path)/' "$f"
		find "inst$gemdir/gems" -type f \( -name '*.o' -o -name '*.c' -o -name '*.so' \
			-o -name '*.time' -o -name gem.build_complete -o -name Makefile \) -delete
		if [ -d "inst$gemdir/extensions" ]; then
			find "inst$gemdir/extensions" -type f \( -name mkmf.log -o -name gem_make.out \) -delete
		fi
	]],
		{ GEM = gem }
	)
end

function package()
	sh.run([[cp -a inst/. "$ROOT"/]])
	zlicense(gem .. "/LICENSE.txt")
	zman(gem .. "/man/ronn.1")
	zman(gem .. "/man/ronn-format.7")
	sh.run(
		[[install -Dm644 "$GEM/completion/bash/ronn" "$ROOT/usr/share/bash-completion/completions/ronn"]],
		{ GEM = gem }
	)
end

function test()
	-- The staged ronn turns a Markdown page into a man page and HTML.
	sh.run(
		[=[
		export GEM_PATH="$ROOT$(gem env gemdir)${GEM_PATH:+:$GEM_PATH}"
		ruby -e "$CHECK"
		w="$(mktemp -d "$PWD/ronn-test.XXXXXX")"
		printf 'zoi(1) -- package manager\n==========================\n\n## SYNOPSIS\n\n`zoi` install <package>\n\n## DESCRIPTION\n\nZoi installs **packages** on Parlex.\n' > "$w/zoi.1.ronn"
		"$ROOT/usr/bin/ronn" --roff --pipe "$w/zoi.1.ronn" > "$w/zoi.1"
		grep -q '^\.TH "ZOI" "1"' "$w/zoi.1"
		grep -q 'Zoi installs' "$w/zoi.1"
		"$ROOT/usr/bin/ronn" --html --pipe "$w/zoi.1.ronn" | grep -qF '<strong>packages</strong>'
		rm -rf "$w"
	]=],
		{ VER = version, CHECK = [==[
require 'ronn'
exit(Ronn::VERSION == ENV.fetch('VER') ? 0 : 1)]==] }
	)
	return true
end
