local version = ZOI.VERSION or "1.19.7"
local sh = REQUIRE("sh")
local sha256 = "abe94507c54cb18f872777b16bdca4aad32b1abdc4c52fe843f1c80fbdf992b8"
-- Gems on RubyGems.org are not signed. The sha256 is the one RubyGems.org
-- publishes for the gem.

-- As Arch Linux's ruby-nokogiri installs it: the gem installed into Ruby's
-- system gem directory, without the build's leftovers (objects, sources,
-- logs) or the gem cache. Built from the gem RubyGems.org publishes (Arch
-- Linux builds upstream's tag archive and its gemspec); its documentation
-- (ri) is not generated.
-- Built as Arch Linux builds it: against the system's libxml2 and libxslt
-- (--use-system-libraries), not the copies the gem carries, and with fat
-- LTO objects. Racc, which it needs, is one of Ruby's bundled gems.

metadata({
	name = "nokogiri",
	repo = "core/ruby",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Nokogiri (鋸) makes it easy and painless to work with XML and HTML from Ruby",
	website = "https://nokogiri.org/",
	git = "https://github.com/sparklemotion/nokogiri",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mike Dalessio, Aaron Patterson and the Nokogiri contributors",
		website = "https://github.com/sparklemotion/nokogiri",
	},
	bins = { "nokogiri" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { pacman = "ruby-nokogiri", apt = "ruby-nokogiri" },
	},
	tags = { "ruby", "library", "xml", "html" },
	sources = {
		{
			url = "https://rubygems.org/downloads/nokogiri-" .. version .. ".gem",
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
					"zoi:@core/gcc",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/ruby",
					"zoi:@core/ruby/mini_portile2",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/ruby",
			"zoi:@core/ruby/mini_portile2",
			"zoi:@core/libxml2",
			"zoi:@core/libxslt",
			"zoi:@core/glibc",
			"zoi:@core/zlib",
		},
	},
})

local gem = "nokogiri-" .. version

function build()
	-- The gem's files (for the license), and the gem installed into a
	-- staging tree as Arch Linux installs it.
	sh.run(
		[[
		gem unpack "$GEM.gem"
		gemdir="$(gem env gemdir)"
		export CFLAGS="${CFLAGS:-} -ffat-lto-objects"
		gem install --local --verbose --ignore-dependencies --no-user-install \
			--no-document --install-dir "inst$gemdir" --bindir inst/usr/bin \
			"$GEM.gem" -- --use-system-libraries
		rm -rf "inst$gemdir/cache"
		# The libxml2 and libxslt sources the gem carries (ports/), unused.
		rm -rf "inst$gemdir/gems/$GEM/ports"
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
	-- The staged gem uses the system's libxml2 and libxslt, parses XML and
	-- HTML, and runs XPath and an XSLT transform.
	sh.run(
		[=[
		export GEM_PATH="$ROOT$(gem env gemdir)${GEM_PATH:+:$GEM_PATH}"
		ruby -e "$CHECK"
	]=],
		{ VER = version, CHECK = [==[
require 'nokogiri'
v = Nokogiri::VERSION_INFO
exit(1) unless v['libxml']['source'] == 'system' && v['libxslt']['source'] == 'system'
d = Nokogiri::XML('<r><a n="1">zoi</a><a n="2">parlex</a></r>')
exit(2) unless d.xpath('//a[@n="2"]').text == 'parlex'
h = Nokogiri::HTML('<p class=x>Hi<b>!</b></p>')
exit(3) unless h.at_css('p.x b').text == '!'
x = Nokogiri::XSLT('<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform"><xsl:template match="/"><o><xsl:value-of select="count(//a)"/></o></xsl:template></xsl:stylesheet>')
exit(x.transform(d).root.text == '2' ? 0 : 4)]==] }
	)
	return true
end
