local version = ZOI.VERSION or "1.3.8"
local sh = REQUIRE("sh")
local sha256 = "b2f1be836e968ccc78ccfce277ea79c72a88633f22306782c16ff23fb415d1e1"
-- Gems on RubyGems.org are not signed. The sha256 is the one RubyGems.org
-- publishes for the gem.

-- As Arch Linux's ruby-concurrent installs it: Concurrent Ruby (concurrency
-- tools; Asciidoctor caches compiled templates with its maps), installed
-- into Ruby's system gem directory, without the build's leftovers or the
-- gem cache. Built from the gem RubyGems.org publishes (Arch Linux builds
-- upstream's tag and its gemspec); its documentation (ri) is not generated.

metadata({
	name = "concurrent-ruby",
	repo = "core/ruby",
	version = version,
	revision = "1",
	description = "Modern concurrency tools for Ruby",
	website = "https://ruby-concurrency.github.io/concurrent-ruby/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jerry D'Antonio, Petr Chalupa and the Ruby Concurrency Team",
		website = "https://rubygems.org/gems/concurrent-ruby",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "rubygem-concurrent-ruby", pacman = "ruby-concurrent", apt = "ruby-concurrent" },
	},
	tags = { "ruby", "library", "concurrency" },
	sources = {
		{
			url = "https://rubygems.org/downloads/concurrent-ruby-" .. version .. ".gem",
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

local gem = "concurrent-ruby-" .. version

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
	-- A concurrent map and a future work with the staged gem.
	sh.run(
		[=[
		export GEM_PATH="$ROOT$(gem env gemdir)${GEM_PATH:+:$GEM_PATH}"
		ruby -e "$CHECK"
	]=],
		{ CHECK = [==[
require 'concurrent'
m = Concurrent::Map.new
m.compute_if_absent(:k) { 41 }
f = Concurrent::Promises.future { m[:k] + 1 }
exit(f.value == 42 ? 0 : 1)]==] }
	)
	return true
end
