local version = ZOI.VERSION or "0.1.2"
-- The commit the v<version> tag named when this version was packaged:
-- the clone is checked against it (upstream publishes no signed archive).
local commit = "8630c76fb5b8e3244eb93db664ebe0356dffc17f"

metadata({
	name = "zync",
	repo = "zillowe",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "rsync over HTTP, with bsdiff residue reduction",
	website = "https://zillowe.qzz.io/docs/akuolwa/zync",
	git = "https://gitlab.com/zillowe/zillowex/akuolwa/zync",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	license = "Apache-2.0",
	bins = { "zync", "zyncmake" },
	types = { "source" },
	tags = { "zillowe", "sync", "cli" },
	platforms = { "linux-amd64" },
})

dependencies({
	build = {
		types = {
			source = {
				required = { "zoi:@core/rust", "zoi:@core/git", "zoi:@core/asciidoctor" },
			},
		},
	},
})

function prepare()
	-- The tag, which must still point at the commit it named when this
	-- version was packaged.
	cmd(
		[[
		rm -rf source
		git clone -q --depth 1 --branch "v$VER" "$URL" source
		test "$(git -C source rev-parse HEAD)" = "$COMMIT"
	]],
		{ check = true, env = { VER = version, URL = PKG.git, COMMIT = commit } }
	)
	cmd("cd source")
	cmd("cargo fetch --locked")
end

function build()
	cmd("cd source")
	cmd("cargo build --release --locked -p zync-cli")
	cmd("asciidoctor --backend manpage --out-file man/zync.1 man/zync.adoc")
	cmd("asciidoctor --backend manpage --out-file man/zyncmake.1 man/zyncmake.adoc")
	cmd("asciidoctor --backend manpage --out-file man/zync.3 man/zync-lib.adoc")
end

function package()
	zcp("source/target/release/zync", "${pkgstore}/bin/zync")
	zcp("source/target/release/zyncmake", "${pkgstore}/bin/zyncmake")
	zman("source/man/zync.1")
	zman("source/man/zyncmake.1")
	zman("source/man/zync.3")
end

function uninstall() end

function test()
	cmd(
		[[
		"$BIN/zync" --version | grep -qF "$VER"
		"$BIN/zyncmake" --version | grep -qF "$VER"
	]],
		{ check = true, env = { BIN = LOCATION.PKGSTORE .. "/bin", VER = version } }
	)
	return true
end
