local version = ZOI.VERSION or "5.2.2"
local sh = REQUIRE("sh")
local sha256 = "d1b5a575fcfa904a5eb66ec0a8f48a2363c7b9c57d50debb42dbab31524ef5e3"
-- Gems on RubyGems.org are not signed. The sha256 is the one RubyGems.org
-- publishes for the gem.

-- As Arch Linux's ruby-slim installs it: Slim (a lightweight HTML
-- templating language; Asciidoctor's tests render custom templates with
-- it), installed into Ruby's system gem directory, without the build's
-- leftovers or the gem cache. Built from the gem RubyGems.org publishes
-- (Arch Linux builds upstream's tag and its gemspec); its documentation
-- (ri) is not generated.

metadata({
	name = "slim",
	repo = "core/ruby",
	version = version,
	revision = "1",
	description = "Slim is a template language whose goal is to reduce the syntax to the essential parts",
	website = "https://slim-template.github.io/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniel Mendler, Andrew Stone and Fred Wu",
		website = "https://rubygems.org/gems/slim",
	},
	bins = { "slimrb" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "rubygem-slim", pacman = "ruby-slim", apt = "ruby-slim" },
	},
	tags = { "ruby", "library", "templates", "html" },
	sources = {
		{
			url = "https://rubygems.org/downloads/slim-" .. version .. ".gem",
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
			"zoi:@core/ruby/temple",
			"zoi:@core/ruby/tilt",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/ruby/temple",
			"zoi:@core/ruby/tilt",
		},
	},
})

local gem = "slim-" .. version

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
	-- A template renders through the staged gem and its program runs.
	sh.run(
		[=[
		export GEM_PATH="$ROOT$(gem env gemdir)${GEM_PATH:+:$GEM_PATH}"
		ruby -e "$CHECK"
		echo 'b hi' | "$ROOT/usr/bin/slimrb" | grep -qF '<b>hi</b>'
	]=],
		{ CHECK = [==[
require 'slim'
html = Slim::Template.new { "p.x = 1 + 1" }.render
exit(html == '<p class="x">2</p>' ? 0 : 1)]==] }
	)
	return true
end
