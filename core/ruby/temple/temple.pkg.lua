local version = ZOI.VERSION or "0.10.7"
local sh = REQUIRE("sh")
local sha256 = "369fe560adb6534674ce232899c2232df614bcb29c5359b05efedff7a57ed9c0"
-- Gems on RubyGems.org are not signed. The sha256 is the one RubyGems.org
-- publishes for the gem.

-- As Arch Linux's ruby-temple installs it: Temple (the template compilation
-- framework Haml and Slim are built on), installed into Ruby's system gem
-- directory, without the build's leftovers or the gem cache. Built from the
-- gem RubyGems.org publishes (Arch Linux builds upstream's tag and its
-- gemspec); its documentation (ri) is not generated.

metadata({
	name = "temple",
	repo = "core/ruby",
	version = version,
	revision = "1",
	description = "Template compilation framework in Ruby",
	website = "https://github.com/judofyr/temple",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Magnus Holm and Daniel Mendler",
		website = "https://rubygems.org/gems/temple",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "rubygem-temple", pacman = "ruby-temple", apt = "ruby-temple" },
	},
	tags = { "ruby", "library", "templates" },
	sources = {
		{
			url = "https://rubygems.org/downloads/temple-" .. version .. ".gem",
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

local gem = "temple-" .. version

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
	-- An expression compiles to Ruby and runs.
	sh.run(
		[=[
		export GEM_PATH="$ROOT$(gem env gemdir)${GEM_PATH:+:$GEM_PATH}"
		ruby -e "$CHECK"
	]=],
		{ CHECK = [==[
require 'temple'
code = Temple::Generators::ArrayBuffer.new.call([:multi, [:static, 'a'], [:dynamic, '1 + 1']])
exit(eval(code) == 'a2' ? 0 : 1)]==] }
	)
	return true
end
