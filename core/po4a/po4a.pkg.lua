local version = ZOI.VERSION or "0.74"
-- po4a releases are not signed. The hash matches Gentoo's Manifest and
-- Alpine Linux's APKBUILD.
local sha512 = "2156b95a62788694b4c47dc651f7a0571b2e15159d6d8bcee0c6b0538aecd5b81012ae76e15ef333a7662f6b1e59b717f8bbe8137126042ae2cfe614db5b6d66"

metadata({
	name = "po4a",
	repo = "core",
	version = version,
	revision = "1",
	description = "Tools for helping translation of documentation",
	website = "https://po4a.org",
	git = "https://github.com/mquinson/po4a",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The po4a authors",
		website = "https://po4a.org",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "cli", "i18n", "documentation" },
	sources = {
		{
			url = "https://github.com/mquinson/po4a/releases/download/v" .. version .. "/po4a-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/docbook-xsl",
					"zoi:@core/gettext",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/perl",
					"zoi:@core/perl/locale-gettext",
					"zoi:@core/perl/module-build",
					"zoi:@core/perl/pod-parser",
					"zoi:@core/perl/sgmls",
					"zoi:@core/perl/term-readkey",
					"zoi:@core/perl/text-wrapi18n",
					"zoi:@core/perl/unicode-linebreak",
					"zoi:@core/perl/yaml-tiny",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gettext",
			"zoi:@core/perl",
			"zoi:@core/perl/unicode-linebreak",
			"zoi:@core/perl/yaml-tiny",
		},
		optional = {
			"zoi:@core/perl/locale-gettext:translated po4a messages",
			"zoi:@core/perl/sgmls:the SGML format",
			"zoi:@core/perl/term-readkey:wrapping to the terminal width",
			"zoi:@core/perl/text-wrapi18n:wrapping of wide characters",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- The text module (also AsciiDoc's and others') takes try/catch from
	-- Syntax::Keyword::Try, which is not packaged; Perl has its own.
	cmd(
		[[
		cd "po4a-$VER/lib/Locale/Po4a"
		sed -i -e "s/^use Syntax::Keyword::Try;/use feature 'try';/" \
			-e 's/^    } catch {/    } catch ($e) {/' \
			-e 's/^        $yamlres = $@;/        $yamlres = $e;/' Text.pm
		test "$(grep -c -e "^use feature 'try';" -e '} catch ($e) {' -e 'yamlres = $e;' Text.pm)" = 3
		if grep -rn 'Syntax::Keyword' .; then exit 1; fi
	]],
		opts
	)
end

function build()
	-- The man pages are made with DocBook XSL, the translations with msgfmt.
	-- As Arch Linux, the commands go to Perl's vendor script directory
	-- (/usr/bin/vendor_perl, on PATH through @core/perl's profile script).
	cmd(
		[[
		cd "po4a-$VER"
		perl Build.PL installdirs=vendor
		LC_ALL=C.UTF-8 perl Build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "po4a-$VER"
		perl Build destdir="$ROOT" install
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("po4a-" .. version .. "/COPYING")
end

function test()
	-- Upstream's test suite exercises every format and Arch Linux does
	-- not run it. The staged po4a (its modules from the staged vendor
	-- directory) extracts a text document's paragraphs into a POT file,
	-- and with one paragraph translated in the PO, writes the translated
	-- document.
	cmd(
		[[
		test -x "$ROOT/usr/bin/vendor_perl/po4a"
		ls "$ROOT"/usr/share/man/man1/po4a.1*
		export PERL5LIB="$ROOT/usr/share/perl5/vendor_perl"
		B="$ROOT/usr/bin/vendor_perl"
		w="$(mktemp -d "$PWD/po4a-test.XXXXXX")"
		cd "$w"
		printf 'Hello world\n\nSecond paragraph\n' > master.txt
		"$B/po4a-updatepo" -f text -m master.txt -M UTF-8 -p master.pot
		grep -qx 'msgid "Hello world"' master.pot
		grep -qx 'msgid "Second paragraph"' master.pot
		perl -0pe 's/msgid "Hello world"\nmsgstr ""/msgid "Hello world"\nmsgstr "Hallo Welt"/; s/charset=CHARSET/charset=UTF-8/' \
			master.pot > de.po
		"$B/po4a-translate" -f text -m master.txt -M UTF-8 -p de.po -l de.txt -k 0
		grep -qx 'Hallo Welt' de.txt
		grep -qx 'Second paragraph' de.txt
		cd - >/dev/null
		rm -rf "$w"
	]],
		opts
	)
	return true
end
