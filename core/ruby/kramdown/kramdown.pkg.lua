local version = ZOI.VERSION or "2.6.1"
local sh = REQUIRE("sh")
local sha256 = "fbef3479b69c875aacb118dde77a40d6cc3a91e2c1d505a4c3f3f9e92d142641"
-- Gems on RubyGems.org are not signed. The sha256 is the one RubyGems.org
-- publishes for the gem.

-- As Arch Linux's ruby-kramdown installs it: the gem installed into Ruby's
-- system gem directory, without the build's leftovers (objects, sources,
-- logs) or the gem cache. Built from the gem RubyGems.org publishes (Arch
-- Linux builds upstream's tag archive and its gemspec); its documentation
-- (ri) is not generated.
-- REXML, which it needs, is one of Ruby's bundled gems.

metadata({
	name = "kramdown",
	repo = "core/ruby",
	version = version,
	revision = "1",
	description = "Fast, pure-Ruby Markdown-superset converter",
	website = "https://kramdown.gettalong.org/",
	git = "https://github.com/gettalong/kramdown",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Leitner",
		website = "https://github.com/gettalong/kramdown",
	},
	bins = { "kramdown" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "ruby-kramdown", apt = "ruby-kramdown" },
	},
	tags = { "ruby", "library", "markdown", "text" },
	sources = {
		{
			url = "https://rubygems.org/downloads/kramdown-" .. version .. ".gem",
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
		},
	},
})

local gem = "kramdown-" .. version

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
	-- Markdown converts to HTML with the staged gem and its program.
	sh.run(
		[=[
		export GEM_PATH="$ROOT$(gem env gemdir)${GEM_PATH:+:$GEM_PATH}"
		ruby -e "$CHECK"
		echo "# Zoi" | "$ROOT/usr/bin/kramdown" | grep -qF '<h1 id="zoi">Zoi</h1>'
	]=],
		{ VER = version, CHECK = [==[
require 'kramdown'
exit(Kramdown::Document.new('*Parlex*').to_html.include?('<em>Parlex</em>') ? 0 : 1)]==] }
	)
	return true
end
