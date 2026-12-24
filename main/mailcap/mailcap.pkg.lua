local version = ZOI.VERSION or "2.1.54"
local sh = REQUIRE("sh")
-- Upstream's release tarball (Pagure releases); the hash matches Fedora's
-- sources file and Alpine Linux's APKBUILD (sha512). Arch Linux builds the
-- same release from the git tag. Upstream signs nothing.
local sha512 =
	"a80caba013b644111f163d8ef74fe801d7266cf4edd38ca723f98fb12a103a24e84a8fca0c569beb05ca0f407437ed1282306b30303c38327b744194c6fe80b2"

-- Fedora's mailcap: /etc/mime.types (file extension to MIME type, read by
-- Python's mimetypes, wl-paste, web servers and many other tools),
-- /etc/mailcap (viewers for MIME types), the nginx flavour of the types
-- list and the mailcap(5) manual page, as Arch Linux builds it.

metadata({
	name = "mailcap",
	repo = "main",
	version = version,
	revision = "1",
	description = "Helper application and MIME type associations for file types",
	website = "https://pagure.io/mailcap",
	git = "https://pagure.io/mailcap",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Fedora Project",
		website = "https://pagure.io/mailcap",
	},
	provides = { "mime-types" },
	backup = {
		"${usrroot}/etc/mailcap",
		"${usrroot}/etc/mime.types",
		"${usrroot}/etc/nginx/mime.types",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "mailcap", pacman = "mailcap", apt = "media-types" },
	},
	tags = { "mime", "data" },
	sources = {
		{
			url = {
				"https://src.fedoraproject.org/repo/pkgs/rpms/mailcap/mailcap-" .. version .. ".tar.xz/sha512/" .. sha512 .. "/mailcap-" .. version .. ".tar.xz",
				"https://pagure.io/releases/mailcap/mailcap-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
					-- the check script
					"zoi:@core/python",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
})

local src = "mailcap-" .. version

function build()
	sh.run([[make -C "$SRC"]], { SRC = src })
end

function package()
	sh.run(
		[[make -C "$SRC" DESTDIR="$ROOT" sysconfdir=/etc mandir=/usr/share/man install]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's check (duplicate types and extensions, as Arch Linux's
	-- check()), then Python's mimetypes reading the staged list.
	sh.run(
		[=[
		make -C "$SRC" check
		test -s "$ROOT/etc/mailcap"
		test -s "$ROOT/etc/nginx/mime.types"
		python3 - "$ROOT/etc/mime.types" <<'PY'
import mimetypes, sys
db = mimetypes.MimeTypes(filenames=(sys.argv[1],))
assert db.guess_type('a.odt')[0] == 'application/vnd.oasis.opendocument.text'
assert db.guess_type('a.webp')[0] == 'image/webp'
assert db.guess_type('a.flac')[0] in ('audio/flac', 'audio/x-flac')
PY
	]=],
		{ SRC = src }
	)
	return true
end
