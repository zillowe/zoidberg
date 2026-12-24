local version = ZOI.VERSION or "1.5.0"
local sh = REQUIRE("sh")
local sha256 = "e3a9e55fe857e44859ce104a84675ab6e8cd59c650a49106a05f55f136425e73"
-- Gems on RubyGems.org are not signed. The sha256 is the one RubyGems.org
-- publishes for the gem.

-- As Arch Linux's ruby-thor installs it: Thor (a toolkit for command-line
-- interfaces; Haml's program uses it), installed into Ruby's system gem
-- directory, without the build's leftovers or the gem cache. Built from the
-- gem RubyGems.org publishes (Arch Linux builds upstream's tag and its
-- gemspec); its documentation (ri) is not generated.

metadata({
	name = "thor",
	repo = "core/ruby",
	version = version,
	revision = "1",
	description = "A toolkit for building powerful command-line interfaces",
	website = "http://whatisthor.com/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Yehuda Katz and José Valim",
		website = "https://rubygems.org/gems/thor",
	},
	bins = { "thor" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "rubygem-thor", pacman = "ruby-thor", apt = "ruby-thor" },
	},
	tags = { "ruby", "library", "cli" },
	sources = {
		{
			url = "https://rubygems.org/downloads/thor-" .. version .. ".gem",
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

local gem = "thor-" .. version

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
	zlicense(gem .. "/LICENSE.md")
end

function test()
	-- A command defined with the staged gem runs.
	sh.run(
		[=[
		export GEM_PATH="$ROOT$(gem env gemdir)${GEM_PATH:+:$GEM_PATH}"
		ruby -e "$CHECK"
		test -x "$ROOT/usr/bin/thor"
	]=],
		{ CHECK = [==[
require 'stringio'
require 'thor'
class Greeter < Thor
  desc 'hi NAME', 'greets'
  def hi(name)
    print "hi #{name}"
  end
end
out = StringIO.new
$stdout = out
Greeter.start(%w[hi Parlex])
$stdout = STDOUT
exit(out.string == 'hi Parlex' ? 0 : 1)]==] }
	)
	return true
end
