local version = ZOI.VERSION or "3.18.3"
local sha512 = "dba76ea2e12ab02c7cc58363e085929177ed17f525b41e194b06149ec16ed7d76f7686f695226e399289751af6e36572b60c1d8c512fd78f4070f005b162bb64"
-- As Arch Linux, fuse-common comes from the libfuse 3 release (Arch's
-- fuse3 pkgbase) and holds the /etc/fuse.conf that fuse2 and fuse3 share.
-- libfuse 3 releases are signed with signify, not OpenPGP, so the tarball
-- is pinned by hash; the hash matches Gentoo's Manifest, and the signify
-- signature was checked against upstream's signify/fuse-3.18.pub when it
-- was pinned. Keep the version and hash in step with core/fuse3.

metadata({
	name = "fuse-common",
	repo = "core",
	version = version,
	revision = "1",
	description = "Common files for fuse2/3 packages",
	website = "https://github.com/libfuse/libfuse",
	git = "https://github.com/libfuse/libfuse",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Miklos Szeredi, Nikolaus Rath, Bernd Schubert and the libfuse contributors",
		website = "https://github.com/libfuse/libfuse",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	backup = {
		"${usrroot}/etc/fuse.conf",
	},
	tags = { "data", "fuse", "filesystem" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/tar",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/libfuse/libfuse/releases/download/fuse-$VER/fuse-$VER.tar.gz" \
			-o "fuse-$VER.tar.gz"
		echo "$SHA512  fuse-$VER.tar.gz" | sha512sum -c -
		tar -xf "fuse-$VER.tar.gz"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		install -vDm644 "fuse-$VER/util/fuse.conf" -t "$ROOT/etc/"
	]],
		opts
	)

	zlicense("fuse-" .. version .. "/GPL2.txt")
end

function test()
	cmd([[test -s "$ROOT/etc/fuse.conf"]], opts)
	return true
end
