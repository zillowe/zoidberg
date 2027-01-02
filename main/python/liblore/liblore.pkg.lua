local version = ZOI.VERSION or "0.10.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- PyPI sdists are not PGP-signed. The file matches the sha256 PyPI
-- publishes.
local sha512 =
	"ed5a35cc7b084ce4f309d3edfd2d89cf9ec5f867265219cc601ca459596464437df7c290eb3da14844c92c4bc065fb96e399269a65094b29f97fb68f7c070124"

-- liblore, with which b4 (@extra/b4) reads public-inbox archives such as
-- lore.kernel.org: a wheel built with setuptools and installed with
-- installer. Checking DKIM and ARC results itself (its optional
-- authheaders) is left out: that module is not packaged.

metadata({
	name = "liblore",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Library for reading public-inbox archives such as lore.kernel.org",
	website = "https://git.kernel.org/pub/scm/utils/liblore/liblore.git/about/",
	git = "https://git.kernel.org/pub/scm/utils/liblore/liblore.git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Konstantin Ryabitsev",
		website = "https://git.kernel.org/pub/scm/utils/liblore/liblore.git",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "python3-liblore" },
	},
	tags = { "python", "library", "email", "git" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/l/liblore/liblore-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/requests",
		},
	},
	test = {
		required = {
			"zoi:@core/python/requests",
		},
	},
})

local src = "liblore-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
end

function test()
	-- The sdist lacks the helpers of upstream's tests (and they need the
	-- responses module, which is not packaged): the staged package splits a
	-- mailbox, orders its thread and reads a patch.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('liblore') == sys.argv[1], version('liblore')
from liblore import LoreNode
from liblore.utils import body_has_diff, get_clean_msgid, get_strict_thread, msg_get_subject, split_mbox
def mail(n, subject, extra='', body='text'):
    return (f'From mboxrd@z Thu Jan  1 00:00:00 1970\nFrom: A <a@example.com>\nSubject: {subject}\n'
            f'Message-Id: <{n}@example.com>\n{extra}\n{body}\n\n').encode()
diff = 'diff --git a/f b/f\n--- a/f\n+++ b/f\n@@ -1 +1 @@\n-a\n+b\n'
box = (mail(1, '[PATCH] f: fix', body=diff) + mail(2, 'Re: [PATCH] f: fix', 'In-Reply-To: <1@example.com>\n')
       + mail(3, 'other'))
msgs = split_mbox(box)
assert [get_clean_msgid(m) for m in msgs] == ['1@example.com', '2@example.com', '3@example.com']
assert msg_get_subject(msgs[1], strip_prefixes=True) != msgs[1]['Subject']
assert body_has_diff(msgs[0].get_content()) and not body_has_diff(msgs[2].get_content())
thread = get_strict_thread(msgs, '1@example.com')
assert {get_clean_msgid(m) for m in thread} == {'1@example.com', '2@example.com'}
LoreNode('https://lore.kernel.org/all/').close()
PY
	]=],
		{ VER = version }
	)
	return true
end
