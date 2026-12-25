local version = ZOI.VERSION or "3.5.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the 3.5.3 tag, as Arch Linux builds it: the PyPI
-- sdist leaves out the tests. Upstream signs nothing; pinned by the sha512
-- Alpine Linux's APKBUILD publishes for it.
local sha512 =
	"df4968715a557ec594b68ade57ef3fa86599338f693fc339acf91a5036cb50c066e900927001ae92ad71b66e16de3cfe4cfbbf9946372428f7a5cbe179c6de8a"

-- srt, a small library (and the srt-* tools) for parsing, changing and
-- writing SubRip subtitles, built as Arch Linux's python-srt. The Vosk
-- Python module (@main/vosk-api:python) writes its subtitles with it.
-- Upstream's tests run in test(), as Arch's check().

metadata({
	name = "srt",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Tools and python library for parsing, modifying, and composing SRT files",
	website = "https://github.com/cdown/srt",
	git = "https://github.com/cdown/srt",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Chris Down",
		website = "https://github.com/cdown/srt",
	},
	bins = {
		"srt",
		"srt-deduplicate",
		"srt-fixed-timeshift",
		"srt-linear-timeshift",
		"srt-lines-matching",
		"srt-mux",
		"srt-normalise",
		"srt-play",
		"srt-process",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		hints = { dnf = "python3-srt", pacman = "python-srt", apt = "python3-srt" },
	},
	tags = { "python", "library", "subtitles", "srt" },
	sources = {
		{
			url = "https://github.com/cdown/srt/archive/refs/tags/" .. version .. ".tar.gz",
			name = "srt-" .. version .. ".tar.gz",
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
	test = {
		required = {
			"zoi:@core/python/hypothesis",
			"zoi:@core/python/pytest",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "srt-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	zdoc(src .. "/README.rst")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (Arch Linux's check()) against the staged module,
	-- then a subtitle parsed and composed again, and the srt tool.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		w="$(mktemp -d "$PWD/srt-test.XXXXXX")"
		cp -r "$SRC/tests" "$w/tests"
		(cd "$w" && PYTHONPATH="$site" python3 -P -m pytest -q tests)
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
import srt
assert version('srt') == sys.argv[1], version('srt')
subs = list(srt.parse("1\n00:00:01,000 --> 00:00:02,500\nzoidberg\n\n"))
assert subs[0].content == 'zoidberg' and subs[0].end.total_seconds() == 2.5
assert srt.compose(subs).startswith('1\n00:00:01,000 --> 00:00:02,500\nzoidberg')
PY
		printf '1\n00:00:01,000 --> 00:00:02,000\nhi\n\n' > t.srt
		PYTHONPATH="$site" python3 -P "$ROOT/usr/bin/srt-fixed-timeshift" --seconds 1 -i t.srt | grep -q '00:00:02,000 --> 00:00:03,000'
		rm -rf "$w"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
