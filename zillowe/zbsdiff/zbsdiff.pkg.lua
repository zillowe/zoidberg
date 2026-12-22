local version = ZOI.VERSION or "1.6.7"
-- The commit the v<version> tag named when this version was packaged:
-- the clone is checked against it (upstream publishes no signed archive).
local commit = "8bcea714dcb067f336aa90e7f88fe31d5c7e4c6f"

metadata({
	name = "zbsdiff",
	repo = "zillowe",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fast and memory saving bsdiff 4.x compatible delta compressor and patcher, fork of qbsdiff.",
	website = "https://zillowe.qzz.io/docs/akuolwa/zbsdiff",
	git = "https://gitlab.com/zillowe/zillowex/akuolwa/zbsdiff",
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
	license = "MIT OR Apache-2.0",
	bins = { "zbsdiff", "zbspatch" },
	types = { "source" },
	tags = { "zillowe", "bsdiff", "cli" },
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
	cmd("cargo build --release --locked -p zbsdiff-cli")
	cmd("asciidoctor --backend manpage --out-file man/zbsdiff.1 man/zbsdiff.adoc")
	cmd("asciidoctor --backend manpage --out-file man/zbspatch.1 man/zbspatch.adoc")
	cmd("asciidoctor --backend manpage --out-file man/zbsdiff.3 man/zbsdiff-lib.adoc")
end

function package()
	zcp("source/target/release/zbsdiff", "${pkgstore}/bin/zbsdiff")
	zcp("source/target/release/zbspatch", "${pkgstore}/bin/zbspatch")
	zman("source/man/zbsdiff.1")
	zman("source/man/zbspatch.1")
	zman("source/man/zbsdiff.3")
end

function uninstall() end

function test()
	-- Diff two files and patch the first back into the second.
	cmd(
		[[
		"$BIN/zbsdiff" --version | grep -qF "$VER"
		seq 1 5000 >zbs-old
		seq 1 5200 | sed 's/7/x/' >zbs-new
		"$BIN/zbsdiff" zbs-old zbs-new zbs-patch
		"$BIN/zbspatch" zbs-old zbs-out zbs-patch
		cmp zbs-new zbs-out
		rm zbs-old zbs-new zbs-patch zbs-out
	]],
		{ check = true, env = { BIN = LOCATION.PKGSTORE .. "/bin", VER = version } }
	)
	return true
end
