local version = ZOI.VERSION or "2.8.9"
local sh = REQUIRE("sh")
local sha256 = "0cd7c7f824e010c072e33f68bc02d85a00aeb6fce05bb4819c03dfd3c140c289"
-- Gems on RubyGems.org are not signed. The sha256 is the one RubyGems.org
-- publishes for the gem.

-- As Arch Linux's ruby-mini_portile2 installs it: the gem installed into Ruby's
-- system gem directory, without the build's leftovers (objects, sources,
-- logs) or the gem cache. Built from the gem RubyGems.org publishes (Arch
-- Linux builds upstream's tag archive and its gemspec); its documentation
-- (ri) is not generated.
-- Nokogiri's gem specification requires it, so RubyGems wants it
-- present to load Nokogiri even when, as here, Nokogiri is built against
-- the system's libxml2 and libxslt and does not use it.

metadata({
	name = "mini_portile2",
	repo = "core/ruby",
	version = version,
	revision = "1",
	description = "Simple autoconf and cmake builder for developers",
	website = "https://github.com/flavorjones/mini_portile",
	git = "https://github.com/flavorjones/mini_portile",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Luis Lavena, Mike Dalessio and Lars Kanis",
		website = "https://github.com/flavorjones/mini_portile",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "ruby-mini_portile2", apt = "ruby-mini-portile2" },
	},
	tags = { "ruby", "library", "build" },
	sources = {
		{
			url = "https://rubygems.org/downloads/mini_portile2-" .. version .. ".gem",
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

local gem = "mini_portile2-" .. version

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
	zlicense(gem .. "/LICENSE.txt")
end

function test()
	-- The staged gem loads and builds a recipe object.
	sh.run(
		[=[
		export GEM_PATH="$ROOT$(gem env gemdir)${GEM_PATH:+:$GEM_PATH}"
		ruby -e "$CHECK"
	]=],
		{ VER = version, CHECK = [==[
require 'mini_portile2'
r = MiniPortile.new('zoi', '1.0')
exit(r.name == 'zoi' && MiniPortile::VERSION == ENV.fetch('VER') ? 0 : 1)]==] }
	)
	return true
end
