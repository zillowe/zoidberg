local version = ZOI.VERSION or "2.10.0"
local sh = REQUIRE("sh")
local sha256 = "b8c832e193e7e1c70a05d1c7154702499982d383c510c89d53127be468bba4f7"
-- Gems on RubyGems.org are not signed. The sha256 is the one RubyGems.org
-- publishes for the gem.

-- As Arch Linux's ruby-tilt installs it: Tilt (a generic interface to Ruby
-- template engines; Haml, Slim and Asciidoctor's template converter use
-- it), installed into Ruby's system gem directory, without the build's
-- leftovers or the gem cache. Built from the gem RubyGems.org publishes
-- (Arch Linux builds upstream's tag and its gemspec); its documentation
-- (ri) is not generated.

metadata({
	name = "tilt",
	repo = "core/ruby",
	version = version,
	revision = "1",
	description = "Generic interface to multiple Ruby template engines",
	website = "https://github.com/jeremyevans/tilt",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ryan Tomayko, Magnus Holm and Jeremy Evans",
		website = "https://rubygems.org/gems/tilt",
	},
	bins = { "tilt" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "rubygem-tilt", pacman = "ruby-tilt", apt = "ruby-tilt" },
	},
	tags = { "ruby", "library", "templates" },
	sources = {
		{
			url = "https://rubygems.org/downloads/tilt-" .. version .. ".gem",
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

local gem = "tilt-" .. version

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
	-- An ERB template renders through the staged gem.
	sh.run(
		[=[
		export GEM_PATH="$ROOT$(gem env gemdir)${GEM_PATH:+:$GEM_PATH}"
		ruby -e "$CHECK"
		test -x "$ROOT/usr/bin/tilt"
	]=],
		{ CHECK = [==[
require 'tilt'
require 'tilt/erb'
exit(Tilt['x.erb'].new { 'Hello <%= name %>!' }.render(nil, name: 'Parlex') == 'Hello Parlex!' ? 0 : 1)]==] }
	)
	return true
end
