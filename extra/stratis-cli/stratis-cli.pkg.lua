local version = ZOI.VERSION or "3.9.3"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream does not sign releases. This is GitHub's archive of the tag,
-- pinned by hash.
local sha512 =
	"673505c2484f78999434f7c92a3a2e488f4f593360e1d8fd79803886fe837d30f00fc358874e9ce82b5df38b657e7b49b1f2347cdefa8512901cc00dbf687814"

metadata({
	name = "stratis-cli",
	repo = "extra",
	version = version,
	revision = "1",
	description = "Command-line tool for Stratis storage pools",
	website = "https://stratis-storage.github.io",
	git = "https://github.com/stratis-storage/stratis-cli",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Stratis developers",
		website = "https://github.com/stratis-storage",
	},
	bins = { "stratis" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "python", "storage", "cli" },
	sources = {
		{
			url = "https://github.com/stratis-storage/stratis-cli/archive/v" .. version .. ".tar.gz",
			name = "stratis-cli-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/docbook/xml",
					"zoi:@core/docbook/xsl",
					"zoi:@core/libxslt",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
				},
			},
		},
	},
	-- What the tests import.
	test = {
		required = {
			"zoi:@core/python/packaging",
			"zoi:@core/python/psutil",
			"zoi:@main/python/dbus-client-gen",
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/dbus-python-client-gen",
			"zoi:@main/python/justbytes",
			"zoi:@main/python/wcwidth",
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/packaging",
			"zoi:@core/python/psutil",
			"zoi:@extra/stratisd",
			"zoi:@main/python/dbus-client-gen",
			"zoi:@main/python/dbus-python-client-gen",
			"zoi:@main/python/justbytes",
			"zoi:@main/python/wcwidth",
		},
	},
})

local src = "stratis-cli-" .. version

function build()
	python.build(src)
	sh.run([[cd "$SRC/docs" && a2x -f manpage stratis.txt]], { SRC = src })
end

function package()
	python.install(src)
	sh.run([[install -Dm644 -t "$ROOT/usr/share/man/man8" "$SRC/docs/stratis.8"]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's unit tests; the others need a running stratisd. Then the
	-- staged tool, without the daemon.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site" PYTHONDONTWRITEBYTECODE=1
		(cd "$SRC" && python3 -m unittest discover --start-directory tests/unit)
		python3 "$ROOT/usr/bin/stratis" --version | grep -qxF "$VER"
		test -s "$ROOT/usr/share/man/man8/stratis.8"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
