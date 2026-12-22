local version = ZOI.VERSION or "2.3.0"
local python = REQUIRE("python")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The source tarball of the v2.3.0 tag from upstream's Fossil repository
-- (upstream's own release downloads are the generated Python package and
-- LibreOffice extension, not the source), with Fedora's lookaside copy of
-- the same file as a second URL. The hash is Fedora's sources file
-- (SHA512). Upstream signs nothing. (Arch Linux repackages the generated
-- Python zip, Grammalecte-fr-v2.3.0.zip.)
local sha512 =
	"4b79c799e905c52be3e24b1fbf03f68e04878bee0e655eea11fcc722d3b896437088aac1061a554593505fde32e40073f7137ae3431777c922a28c4bc4c0b0df"

-- Grammalecte, the French grammar and typography checker, built from
-- source as Fedora builds it: upstream's make.py compiles the French rules
-- and dictionaries into the Python package and the LibreOffice extension.
--   main:        the Python package (grammalecte), the command-line
--                checker and the HTTP server, installed from the
--                generated package's wheel as Arch Linux installs it
--                (grammalecte-cli and grammalecte-server, without .py)
--   libreoffice: the Writer extension (Fedora's libreoffice-grammalecte),
--                unpacked into LibreOffice's shared extensions with its
--                Python package linked to the main package's, as Fedora
--                does
-- KDE's grammar checker plugin (@main/kde/ktextaddons) runs the
-- command-line checker. The HTTP server's Bottle (bottle.py, MIT) stays
-- the copy upstream bundles: Bottle is not packaged.

metadata({
	name = "grammalecte",
	repo = "main",
	version = version,
	revision = "1",
	description = "French grammar and typographic checker",
	website = "https://grammalecte.net/",
	git = "https://grammalecte.net:8080/",
	-- The checker is GPL-3.0-only; the dictionaries MPL-2.0, the thesaurus
	-- and hyphenation patterns LGPL-2.1-or-later; the bundled Bottle MIT.
	license = "GPL-3.0-only AND MPL-2.0 AND LGPL-2.1-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Olivier R. and the Grammalecte contributors",
		website = "https://grammalecte.net/",
	},
	sub_packages = { "main", "libreoffice" },
	main_subs = { "main" },
	sub_bins = {
		main = { "grammalecte-cli", "grammalecte-server" },
		libreoffice = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	sub_compat = {
		main = {
			commands = { "grammalecte-cli" },
			hints = { dnf = "python3-grammalecte", pacman = "grammalecte" },
		},
		libreoffice = {
			hints = { dnf = "libreoffice-grammalecte" },
		},
	},
	tags = { "python", "grammar", "french", "spell-checker", "libreoffice" },
	sources = {
		{
			url = {
				"https://grammalecte.net:8080/tarball/v" .. version .. "/grammalecte-" .. version .. ".tar.gz",
				"https://src.fedoraproject.org/repo/pkgs/grammalecte/grammalecte-"
					.. version
					.. ".tar.gz/sha512/"
					.. sha512
					.. "/grammalecte-"
					.. version
					.. ".tar.gz",
			},
			name = "grammalecte-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/unzip",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/python",
				},
			},
			libreoffice = {
				required = {
					"zoi:@main/grammalecte",
					"zoi:@main/libreoffice",
				},
			},
		},
	},
})

local src = "grammalecte-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			# The French rules, dictionaries, Python package and extension.
			python3 make.py fr
			test -f "_build/Grammalecte-fr-v$VER.zip"
			test -f "_build/Grammalecte-fr-v$VER.oxt"
			rm -rf python && mkdir python
			unzip -q "_build/Grammalecte-fr-v$VER.zip" -d python
		]],
			{ SRC = src, VER = version }
		)
		python.build(src .. "/python")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		python.install(src .. "/python")
		sh.run([[
			mv "$ROOT/usr/bin/grammalecte-cli.py" "$ROOT/usr/bin/grammalecte-cli"
			mv "$ROOT/usr/bin/grammalecte-server.py" "$ROOT/usr/bin/grammalecte-server"
		]])
		zdoc(src .. "/python/README.txt")
	elseif sub == "libreoffice" then
		-- The extension without its copy of the Python package and
		-- command, which link to the main package's (as Fedora).
		sh.run(
			[[
			ext="$ROOT/usr/lib/libreoffice/share/extensions/grammalecte"
			install -d "$ext"
			unzip -q "$SRC/_build/Grammalecte-fr-v$VER.oxt" -d "$ext" \
				-x "pythonpath/grammalecte-cli.py" -x "pythonpath/grammalecte/*"
			find "$ext" -type f -exec chmod 0644 {} +
			site="$(python3 -c 'import sysconfig; print(sysconfig.get_path("purelib"))')"
			ln -s "$site/grammalecte" "$ext/pythonpath/grammalecte"
			ln -s /usr/bin/grammalecte-cli "$ext/pythonpath/grammalecte-cli.py"
		]],
			{ SRC = src, VER = version }
		)
		zdoc(src .. "/gc_lang/fr/changelog.md")
	end

	zlicense(src .. "/LICENSE.txt")
	zlicense(src .. "/LICENSE.fr.txt")
	sh.run([[
		mkdir -p dict-licenses
		cp "$SRC"/gc_lang/fr/oxt/Dictionnaires/dictionaries/README*.txt dict-licenses/
	]], { SRC = src })
	zlicense("dict-licenses", "dictionaries")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's unit tests against the staged package, as Fedora
		-- runs them; then the staged
		-- module finds the agreement error in a French sentence.
		main = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			(cd "$SRC" && PYTHONPATH="$site" python3 -m unittest)
			PYTHONPATH="$site" python3 -c '
import grammalecte
gc = grammalecte.GrammarChecker("fr")
grammar, spelling = gc.getParagraphErrors("Les chat sont noirs.")
assert grammar, (grammar, spelling)
'
			PYTHONPATH="$site" python3 "$ROOT/usr/bin/grammalecte-cli" --help >/dev/null
			test -x "$ROOT/usr/bin/grammalecte-server"
		]],
		libreoffice = [[
			ext="$ROOT/usr/lib/libreoffice/share/extensions/grammalecte"
			test -f "$ext/META-INF/manifest.xml"
			test -f "$ext/description.xml"
			test -L "$ext/pythonpath/grammalecte"
			test -L "$ext/pythonpath/grammalecte-cli.py"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
