local version = ZOI.VERSION or "1.1.0"
local sh = REQUIRE("sh")
local sha256 = "fb39745516427d2988543bf01fc4cf0ab1149476382393e0e9c48592f6581729"
-- Gems on RubyGems.org are not signed. The sha256 is the one RubyGems.org
-- publishes for the gem.

-- As Arch Linux's ruby-kramdown-parser-gfm installs it: the gem installed into Ruby's
-- system gem directory, without the build's leftovers (objects, sources,
-- logs) or the gem cache. Built from the gem RubyGems.org publishes (Arch
-- Linux builds upstream's tag archive and its gemspec); its documentation
-- (ri) is not generated.

metadata({
	name = "kramdown-parser-gfm",
	repo = "core/ruby",
	version = version,
	revision = "1",
	description = "A kramdown parser for the GitHub Flavored Markdown dialect",
	website = "https://github.com/kramdown/parser-gfm",
	git = "https://github.com/kramdown/parser-gfm",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Leitner",
		website = "https://github.com/kramdown/parser-gfm",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "ruby-kramdown-parser-gfm", apt = "ruby-kramdown-parser-gfm" },
	},
	tags = { "ruby", "library", "markdown", "text" },
	sources = {
		{
			url = "https://rubygems.org/downloads/kramdown-parser-gfm-" .. version .. ".gem",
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
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/ruby/kramdown",
		},
	},
})

local gem = "kramdown-parser-gfm-" .. version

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
	zlicense(gem .. "/COPYING")
end

function test()
	-- A GFM fenced code block and strike-through convert with the staged
	-- gem.
	sh.run(
		[=[
		export GEM_PATH="$ROOT$(gem env gemdir)${GEM_PATH:+:$GEM_PATH}"
		ruby -e "$CHECK"
	]=],
		{ VER = version, CHECK = [==[
require 'kramdown'
require 'kramdown-parser-gfm'
h = Kramdown::Document.new("~~old~~\n\n```ruby\nputs 1\n```\n", input: 'GFM').to_html
exit(h.include?('<del>old</del>') && h.include?('language-ruby') ? 0 : 1)]==] }
	)
	return true
end
