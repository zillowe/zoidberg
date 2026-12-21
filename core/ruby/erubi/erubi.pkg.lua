local version = ZOI.VERSION or "1.13.1"
local sh = REQUIRE("sh")
local sha256 = "a082103b0885dbc5ecf1172fede897f9ebdb745a4b97a5e8dc63953db1ee4ad9"
-- Gems on RubyGems.org are not signed. The sha256 is the one RubyGems.org
-- publishes for the gem.

-- As Arch Linux's ruby-erubi installs it: Erubi (an ERB template engine;
-- Asciidoctor's tests render ERB templates with it), installed into Ruby's
-- system gem directory, without the build's leftovers or the gem cache.
-- Built from the gem RubyGems.org publishes (Arch Linux builds upstream's
-- tag and its gemspec); its documentation (ri) is not generated.

metadata({
	name = "erubi",
	repo = "core/ruby",
	version = version,
	revision = "1",
	description = "Small ERB Implementation",
	website = "https://github.com/jeremyevans/erubi",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jeremy Evans and kuwata-lab.com",
		website = "https://rubygems.org/gems/erubi",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "rubygem-erubi", pacman = "ruby-erubi", apt = "ruby-erubi" },
	},
	tags = { "ruby", "library", "templates" },
	sources = {
		{
			url = "https://rubygems.org/downloads/erubi-" .. version .. ".gem",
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

local gem = "erubi-" .. version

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
	zlicense(gem .. "/MIT-LICENSE")
end

function test()
	-- An ERB template compiles and renders with the staged gem.
	sh.run(
		[=[
		export GEM_PATH="$ROOT$(gem env gemdir)${GEM_PATH:+:$GEM_PATH}"
		ruby -e "$CHECK"
	]=],
		{ CHECK = [==[
require 'erubi'
name = 'Parlex'
exit(eval(Erubi::Engine.new('Hello <%= name %>!').src) == 'Hello Parlex!' ? 0 : 1)]==] }
	)
	return true
end
