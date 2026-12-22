local version = ZOI.VERSION or "1.1.3"
local sh = REQUIRE("sh")
local sha256 = "dc530018a4684512f8f38143cd2a096c9f02a1fc2459edcfe534787a7fc77d4b"
-- Gems on RubyGems.org are not signed. The sha256 is the one RubyGems.org
-- publishes for the gem.

-- As Arch Linux's ruby-coderay installs it: CodeRay (a syntax highlighter;
-- Asciidoctor highlights source blocks with it), installed into Ruby's
-- system gem directory, without the build's leftovers or the gem cache.
-- Built from the gem RubyGems.org publishes (Arch Linux builds upstream's
-- tag and its gemspec); its documentation (ri) is not generated.

metadata({
	name = "coderay",
	repo = "core/ruby",
	version = version,
	revision = "1",
	description = "Fast syntax highlighting for selected languages",
	website = "https://github.com/rubychan/coderay",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kornelius Kalnbach",
		website = "https://rubygems.org/gems/coderay",
	},
	bins = { "coderay" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "rubygem-coderay", pacman = "ruby-coderay", apt = "ruby-coderay" },
	},
	tags = { "ruby", "library", "syntax-highlighting" },
	sources = {
		{
			url = "https://rubygems.org/downloads/coderay-" .. version .. ".gem",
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

local gem = "coderay-" .. version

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
	-- Ruby code is highlighted as HTML with the staged gem.
	sh.run(
		[=[
		export GEM_PATH="$ROOT$(gem env gemdir)${GEM_PATH:+:$GEM_PATH}"
		ruby -e "$CHECK"
		test -x "$ROOT/usr/bin/coderay"
	]=],
		{ CHECK = [==[
require 'coderay'
exit(CodeRay.scan('def f; end', :ruby).html.include?('<span class="keyword">def</span>') ? 0 : 1)]==] }
	)
	return true
end
