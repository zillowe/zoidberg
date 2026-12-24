local version = ZOI.VERSION or "5.1.0"
local sh = REQUIRE("sh")
local sha256 = "b77c632842ab7f5147940212f0345808cccfbce864fd5b631d7d12a35ac85452"
-- Gems on RubyGems.org are not signed. The sha256 is the one RubyGems.org
-- publishes for the gem.

-- As Arch Linux's ruby-rouge installs it: Rouge (a syntax highlighter
-- compatible with Pygments' styles; Asciidoctor highlights source blocks
-- with it), installed into Ruby's system gem directory, without the build's
-- leftovers or the gem cache. Built from the gem RubyGems.org publishes
-- (Arch Linux builds upstream's tag and its gemspec); its documentation
-- (ri) is not generated.

metadata({
	name = "rouge",
	repo = "core/ruby",
	version = version,
	revision = "1",
	description = "A pure Ruby code highlighter that is compatible with Pygments",
	website = "https://rouge.jneen.net/",
	license = "MIT AND BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jeanine Adkisson",
		website = "https://rubygems.org/gems/rouge",
	},
	bins = { "rougify" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "rubygem-rouge", pacman = "ruby-rouge", apt = "ruby-rouge" },
	},
	tags = { "ruby", "library", "syntax-highlighting" },
	sources = {
		{
			url = "https://rubygems.org/downloads/rouge-" .. version .. ".gem",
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

local gem = "rouge-" .. version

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
	-- Ruby code is highlighted as HTML with the staged gem and its program
	-- runs.
	sh.run(
		[=[
		export GEM_PATH="$ROOT$(gem env gemdir)${GEM_PATH:+:$GEM_PATH}"
		ruby -e "$CHECK"
		"$ROOT/usr/bin/rougify" list | grep -q "^ruby:"
	]=],
		{ CHECK = [==[
require 'rouge'
html = Rouge::Formatters::HTML.new.format(Rouge::Lexers::Ruby.new.lex('def f; end'))
exit(html.include?('<span class="k">def</span>') ? 0 : 1)]==] }
	)
	return true
end
