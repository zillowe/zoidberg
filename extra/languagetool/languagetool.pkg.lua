local version = ZOI.VERSION or "6.3"
local sh = REQUIRE("sh")
-- Repackaged upstream build (Zoidberg guidelines, 3.4): LanguageTool is
-- built with Maven, which Zoidberg does not package, from a dependency
-- closure of prebuilt jars on Maven Central. For 6.8 that is 233 runtime
-- artifacts (LanguageTool's own language modules, Lucene, Morfologik,
-- Jetty, Netty, Hadoop and Solr clients, Jackson, ...) before Maven's
-- plugins and their dependencies, and 174 of the 233 are published with
-- SHA-1 checksums only. Maven itself builds only with Maven. Every one of
-- those jars is a prebuilt binary, so a build from them could not go in
-- main either. Move this to a source build once Zoidberg packages Maven
-- and builds the Java libraries LanguageTool needs.
--
-- Upstream's stand-alone release zip from its download server: the
-- programs, the language modules and their data, and the libraries the
-- assembly bundles (libs/). Version 6.3, the newest zip whose hash any
-- trusted source publishes: the sha512 is Gentoo's Manifest. Upstream
-- signs nothing and publishes no checksums; its newest zip is 6.6, and
-- 6.7 and later are only released as source and on Maven Central. To move
-- to 6.6, download LanguageTool-6.6.zip and record its sha512.
local sha512 =
	"c5c3726ef358ad6ad5e984c7b65192ff6f2858bd5bd6e9d3ad935409b17135d84eec5e660accd097de93fbd16ecfc428d70458d2ea28a6875361d87a0219cefc"

-- LanguageTool, the style and grammar checker for more than 30 languages:
-- the zip unpacked as upstream ships it into /usr/share/languagetool, the
-- programs started by small scripts in /usr/bin (as nixpkgs does):
--   languagetool              the desktop program (needs the JRE's
--                             desktop parts, @main/jdk-openjdk:jre)
--   languagetool-commandline  checks text files or standard input
--   languagetool-http-server  the HTTP server (org.languagetool.server.
--                             HTTPServer) that KDE's ktextaddons and
--                             LibreOffice can use as a local
--                             LanguageTool, at http://localhost:8081/v2
-- and languagetool.service, after Arch Linux's, running that server as a
-- dynamic user on port 8081.

metadata({
	name = "languagetool",
	repo = "extra",
	version = version,
	revision = "1",
	-- Upstream's jars, byte for byte (no native code).
	debug = { strip = false },
	description = "Style and grammar checker for more than 30 languages",
	website = "https://languagetool.org/",
	git = "https://github.com/languagetool-org/languagetool",
	-- LanguageTool is LGPL-2.1-or-later; the bundled libraries' licenses are
	-- in third-party-licenses/ (Apache-2.0, BSD, MIT, EPL, ...), staged
	-- with it.
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniel Naber and the LanguageTool contributors",
		website = "https://languagetool.org/",
	},
	bins = { "languagetool", "languagetool-commandline", "languagetool-http-server" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "pre-compiled" },
	compat = {
		commands = { "languagetool" },
		hints = { pacman = "languagetool" },
	},
	tags = { "java", "grammar", "spell-checker", "proofreading", "nlp" },
	sources = {
		{
			url = "https://languagetool.org/download/LanguageTool-" .. version .. ".zip",
			sha512 = sha512,
			-- Unpacked by prepare() with unzip, which keeps the files' modes.
			extract = false,
		},
	},
})

dependencies({
	build = {
		types = {
			["pre-compiled"] = {
				required = {
					"zoi:@core/coreutils",
					"zoi:@core/unzip",
					-- test() runs the command-line checker.
					"zoi:@main/jdk-openjdk",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@main/jdk-openjdk",
		},
		optional = {
			"zoi:@main/jdk-openjdk:jre: the desktop program (languagetool)",
		},
	},
})

local src = "LanguageTool-" .. version
local xml_limits = "-Djdk.xml.totalEntitySizeLimit=0 -Djdk.xml.maxGeneralEntitySizeLimit=0 -Djdk.xml.entityExpansionLimit=0"

function prepare()
	sh.run([[
		rm -rf "$SRC"
		unzip -q "$SRC.zip"
		test -f "$SRC/languagetool-commandline.jar"
	]], { SRC = src })
end

function package()
	sh.run(
		[[
		share="$ROOT/usr/share/languagetool"
		install -d "$share" "$ROOT/usr/bin"
		cp -a "$SRC"/. "$share"/
		# The Windows scripts are of no use here.
		rm -f "$share/testrules.bat"
		# Its rule files are larger than Java's limits for XML entities.
		launcher() {
			printf '#!/bin/bash\n# %s\nexec java %s %s "$@"\n' "$2" "$XML" "$3" > "$ROOT/usr/bin/$1"
			chmod 755 "$ROOT/usr/bin/$1"
		}
		launcher languagetool "LanguageTool's desktop program." \
			"-jar /usr/share/languagetool/languagetool.jar"
		launcher languagetool-commandline "LanguageTool's command-line checker." \
			"-jar /usr/share/languagetool/languagetool-commandline.jar"
		launcher languagetool-http-server "LanguageTool's HTTP server (--port, --allow-origin, --config)." \
			"-cp /usr/share/languagetool/languagetool-server.jar org.languagetool.server.HTTPServer"
		install -Dm644 "$PKGLUADIR/files/languagetool.service" \
			"$ROOT/usr/lib/systemd/system/languagetool.service"
	]],
		{ SRC = src, XML = xml_limits }
	)
	zlicense(src .. "/COPYING.txt")
	zlicense(src .. "/third-party-licenses")
	zdoc(src .. "/README.md")
	zdoc(src .. "/CHANGES.md")
end

function test()
	-- The staged command-line checker finds the article error in an English
	-- sentence, and the HTTP server's class is in the server jar.
	sh.run(
		[[
		share="$ROOT/usr/share/languagetool"
		out="$(echo 'This is a example sentence.' \
			| java $XML -jar "$share/languagetool-commandline.jar" -l en-US -)"
		printf '%s\n' "$out" | grep -q 'EN_A_VS_AN'
		unzip -l "$share/languagetool-server.jar" | grep -q 'org/languagetool/server/HTTPServer.class'
		for b in languagetool languagetool-commandline languagetool-http-server; do
			test -x "$ROOT/usr/bin/$b"
		done
		test -f "$ROOT/usr/lib/systemd/system/languagetool.service"
	]],
		{ XML = xml_limits }
	)
	return true
end
