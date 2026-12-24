local version = ZOI.VERSION or "1.1.3"
local sh = REQUIRE("sh")
local sha256 = "75bdfeaa17e4af168fae2c262867b2992087aef39d8580965cb90d37a7d093c2"
-- Gems on RubyGems.org are not signed. The sha256 is the one RubyGems.org
-- publishes for the gem.

-- As Arch Linux's ruby-mustache installs it: the gem installed into Ruby's
-- system gem directory, without the build's leftovers (objects, sources,
-- logs) or the gem cache. Built from the gem RubyGems.org publishes (Arch
-- Linux builds upstream's tag archive and its gemspec); its documentation
-- (ri) is not generated.

metadata({
	name = "mustache",
	repo = "core/ruby",
	version = version,
	revision = "1",
	description = "Logic-less Ruby templates",
	website = "https://mustache.github.io/",
	git = "https://github.com/mustache/mustache",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Chris Wanstrath, Magnus Holm, Pieter van de Bruggen and Ricardo Mendes",
		website = "https://github.com/mustache/mustache",
	},
	bins = { "mustache" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "ruby-mustache", apt = "ruby-mustache" },
	},
	tags = { "ruby", "library", "templates" },
	sources = {
		{
			url = "https://rubygems.org/downloads/mustache-" .. version .. ".gem",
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

local gem = "mustache-" .. version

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
	zlicense(gem .. "/LICENSE")
end

function test()
	-- A template renders with the staged gem; its program is staged.
	sh.run(
		[=[
		export GEM_PATH="$ROOT$(gem env gemdir)${GEM_PATH:+:$GEM_PATH}"
		ruby -e "$CHECK"
		test -x "$ROOT/usr/bin/mustache"
	]=],
		{ VER = version, CHECK = [==[
require 'mustache'
exit(Mustache.render('Hello {{name}}!', name: 'Parlex') == 'Hello Parlex!' ? 0 : 1)]==] }
	)
	return true
end
