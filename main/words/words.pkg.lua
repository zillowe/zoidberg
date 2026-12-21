local version = ZOI.VERSION or "2.1"
local sh = REQUIRE("sh")
local gnu = "https://ftp.gnu.org/gnu/aspell/dict/"

-- The word lists for /usr/share/dict, built as Arch Linux builds its
-- words package: from GNU Aspell's dictionaries (American and British
-- English from SCOWL, Catalan, Finnish, French, German old and new
-- spelling, Italian and Spanish), uncompressed with Aspell's preunzip,
-- converted to UTF-8, stripped of affix flags and sorted. Instead of
-- Arch's pacman hook that links /usr/share/dict/words by the system
-- locale, /usr/share/dict/words points at American English, as Debian's
-- default (programs that want another list read it by name).
-- The tarballs are pinned by the sha256 sums of Arch Linux's PKGBUILD:
-- their signatures are made with DSA-1024 keys (the Aspell dictionary
-- upload key and Kevin Atkinson's), which Zoi rejects.

metadata({
	name = "words",
	repo = "main",
	version = version,
	revision = "1",
	description = "A collection of international word lists for /usr/share/dict",
	website = "https://ftp.gnu.org/gnu/aspell/dict/0index.html",
	-- As Arch Linux: the German, Catalan, Finnish, French, Italian and
	-- Spanish lists GPL-2.0, the English ones SCOWL's and Ispell's
	-- permissive licenses.
	license = "GPL-2.0-only AND LicenseRef-SCOWL AND LicenseRef-Ispell",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kevin Atkinson and the GNU Aspell dictionary authors",
		website = "http://wordlist.aspell.net",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "words", pacman = "words", apt = "wamerican" },
	},
	tags = { "dictionary", "data" },
	sources = {
		{
			url = gnu .. "en/aspell6-en-2020.12.07-0.tar.bz2",
			sha256 = "4c8f734a28a088b88bb6481fcf972d0b2c3dc8da944f7673283ce487eac49fb3",
		},
		{
			url = gnu .. "ca/aspell6-ca-2.1.5-1.tar.bz2",
			sha256 = "ebdae47edf87357a4df137dd754737e6417452540cb1ed34b545ccfd66f165b9",
		},
		{
			url = gnu .. "fi/aspell6-fi-0.7-0.tar.bz2",
			sha256 = "f8d7f07b4511e606eb56392ddaa76fd29918006331795e5942ad11b510d0a51d",
		},
		{
			url = gnu .. "fr/aspell-fr-0.50-3.tar.bz2",
			sha256 = "f9421047519d2af9a7a466e4336f6e6ea55206b356cd33c8bd18cb626bf2ce91",
		},
		{
			url = gnu .. "de-alt/aspell6-de-alt-2.1-1.tar.bz2",
			sha256 = "36d13c6c743a6b1ff05fb1af79134e118e5a94db06ba40c076636f9d04158c73",
		},
		{
			url = gnu .. "it/aspell6-it-2.2_20050523-0.tar.bz2",
			sha256 = "3b19dc709924783c8d87111aa9653dc6c000e845183778abee750215d83aaebd",
		},
		{
			url = gnu .. "de/aspell-de-0.50-2.tar.bz2",
			sha256 = "f1b6f23d694fc12da193de5d5d2232797e87aecf684d8aa5872d83176eeb84ba",
		},
		{
			url = gnu .. "es/aspell6-es-1.11-2.tar.bz2",
			sha256 = "ad367fa1e7069c72eb7ae37e4d39c30a44d32a6aa73cedccbd0d06a69018afcc",
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- preunzip, for the compressed word lists
					"zoi:@main/aspell",
					"zoi:@core/bzip2",
					"zoi:@core/coreutils",
					"zoi:@core/findutils",
					-- iconv
					"zoi:@core/glibc",
					"zoi:@core/tar",
				},
			},
		},
	},
})

function build()
	sh.run([[
		rm -rf words
		mkdir words
		find . -name '*.cwl' -not -path './words/*' -exec cp '{}' words/ \;
		cd words
		preunzip ./*.cwl
		for wl in *.wl; do
			iconv --from-code=ISO-8859-1 --to-code=UTF-8 "$wl" |
				cut -d '/' -f 1 | LC_ALL=C sort -df > "$wl.utf8"
		done
		rm ./*.wl
		cat en-common.wl.utf8 en_US* | sort -u | LC_ALL=C sort -df > us-merged
		cat en-common.wl.utf8 en_GB* | sort -u | LC_ALL=C sort -df > gb-merged
		cat de-only.wl.utf8 de_* | sort -u | LC_ALL=C sort -df > de-merged
		# Each dictionary's copyright notice, named by its language.
		mkdir copy
		for c in ../aspell*/Copyright; do
			lang="$(basename "$(dirname "$c")" | sed -E 's/^aspell6?-//; s/-[0-9].*$//')"
			cp "$c" "copy/copyright-$lang"
		done
	]])
end

function package()
	sh.run([[
		cd words
		d="$ROOT/usr/share/dict"
		install -Dm644 us-merged "$d/american-english"
		install -Dm644 gb-merged "$d/british-english"
		ln -s american-english "$d/usa"
		ln -s british-english "$d/british"
		install -Dm644 ca-common.wl.utf8 "$d/catala"
		ln -s catala "$d/catalan"
		install -Dm644 de-merged "$d/ngerman"
		install -Dm644 de-alt.wl.utf8 "$d/ogerman"
		ln -s ngerman "$d/german"
		install -Dm644 fr-40-only.wl.utf8 "$d/french"
		install -Dm644 es.wl.utf8 "$d/spanish"
		install -Dm644 fi.wl.utf8 "$d/finnish"
		install -Dm644 it.wl.utf8 "$d/italian"
		ln -s american-english "$d/words"
		install -Dm644 -t "$ROOT/usr/share/licenses/words" copy/*
	]])
end

function test()
	-- Every list is non-empty UTF-8 and sorted as look(1) expects, holds
	-- words of its language, and /usr/share/dict/words resolves.
	sh.run([[
		d="$ROOT/usr/share/dict"
		for f in american-english british-english catala ngerman ogerman french spanish finnish italian; do
			test -s "$d/$f"
			iconv -f UTF-8 -t UTF-8 "$d/$f" >/dev/null
			LC_ALL=C sort -df -c "$d/$f"
		done
		grep -qx 'color' "$d/american-english"
		grep -qx 'colour' "$d/british-english"
		if grep -qx 'colour' "$d/american-english"; then exit 1; fi
		grep -qx 'Straße' "$d/ngerman"
		grep -qx 'française' "$d/french"
		test "$(readlink "$d/words")" = american-english
		test "$(wc -l < "$d/words")" -gt 50000
		ls "$ROOT"/usr/share/licenses/words/copyright-* >/dev/null
	]])
	return true
end
