local version = ZOI.VERSION or "1.25.2"
-- Upstream publishes no tarball or signature; Arch Linux builds the tag from
-- git. This is GitHub's archive of the v1.25.2 tag, pinned by hash; it
-- matches Alpine Linux's APKBUILD and Gentoo's Manifest (sha512). Fedora is
-- still at 1.25.1; 1.25.2 fixes CVE-2026-111361 and CVE-2026-114236. The Go
-- modules are vendored in the tag (vendor/).
local sha512 =
	"8e92bca3f06b488f92e3484b9fa69a9d96b1e72295b71cc48d9110f298cf4a376ddf806cf886060a438e40a2fffeb68930d54c3e6687cbcdb536dd09b3435797"

-- skopeo, which copies, inspects, signs and deletes container images in
-- registries and local stores without a daemon, as Arch Linux builds it:
-- position-independent, dynamically linked SQLite, the btrfs storage
-- driver, the manual pages (go-md2man) and shell completions; also, as
-- shadow's libsubid exists, subordinate IDs read through libsubid. The
-- OSTree transport stays off (upstream made it opt-in; Arch Linux and
-- Fedora leave it off). The policy and registries.d defaults come from
-- containers-common.

metadata({
	name = "skopeo",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Work with remote images registries - retrieving information, images, signing content",
	website = "https://github.com/containers/skopeo",
	git = "https://github.com/containers/skopeo",
	-- As Fedora: skopeo is Apache-2.0; the vendored modules add the rest.
	license = "Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND ISC AND MIT AND MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Containers Organization",
		website = "https://github.com/containers/skopeo",
	},
	bins = { "skopeo" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "skopeo" },
		hints = { dnf = "skopeo", pacman = "skopeo", apt = "skopeo" },
	},
	tags = { "go", "containers", "cli", "oci" },
	sources = {
		{
			url = "https://github.com/containers/skopeo/archive/v" .. version .. "/skopeo-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/btrfs-progs",
					"zoi:@core/gcc",
					"zoi:@core/go",
					"zoi:@core/gpgme",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/shadow",
					"zoi:@core/sqlite",
					"zoi:@main/go-md2man",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gpgme",
			"zoi:@core/shadow",
			"zoi:@core/sqlite",
			"zoi:@main/containers-common",
		},
	},
})

local src = "skopeo-" .. version
-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = {
		SRC = src,
		VER = version,
		BUILDTAGS = "containers_image_ostree_stub libsqlite3 libsubid",
	},
}
-- Go's caches stay in the build directory; GOPROXY=off keeps the build on
-- the vendored modules.
local go_env = [[
	export GOPATH="$PWD/gopath" GOCACHE="$PWD/gocache" GOPROXY=off GOFLAGS=-mod=vendor
	export CGO_LDFLAGS="${LDFLAGS:-}" CGO_CFLAGS="${CFLAGS:-}" CGO_CPPFLAGS="${CPPFLAGS:-}" CGO_CXXFLAGS="${CXXFLAGS:-}"
]]

function prepare()
	-- As Arch Linux: bin/skopeo is a file target, and Go's own compiler flags.
	cmd(
		[[
		cd "$SRC"
		sed -i 's|.PHONY: bin/skopeo||' Makefile
		sed -i 's|-gcflags "$(GOGCFLAGS)"||' Makefile
	]],
		opts
	)
end

function build()
	cmd(
		go_env .. [[
		cd "$SRC"
		make bin/skopeo GO_DYN_FLAGS="-buildmode=pie -trimpath" BUILDTAGS="$BUILDTAGS"
		make docs
		readelf -d bin/skopeo | grep -q 'libsubid\.so'
		readelf -d bin/skopeo | grep -q 'libsqlite3\.so'
	]],
		opts
	)
end

function package()
	cmd(
		go_env .. [[
		make -C "$SRC" DESTDIR="$ROOT" PREFIX=/usr BUILDTAGS="$BUILDTAGS" install
		# containers-common provides these.
		rm -rf "$ROOT/etc/containers/registries.d"
		rm "$ROOT/etc/containers/policy.json"
		rmdir "$ROOT/etc/containers" "$ROOT/etc" 2>/dev/null || true
	]],
		opts
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged skopeo copies a small OCI image (one layer, made here) from
	-- an OCI layout into a directory, and reads its manifest back: no
	-- registry or network needed.
	cmd(
		[=[
		s="$ROOT/usr/bin/skopeo"
		"$s" --version | grep -qF "skopeo version $VER"
		case "$(uname -m)" in
			x86_64) arch=amd64 ;;
			aarch64) arch=arm64 ;;
			*) arch="$(uname -m)" ;;
		esac
		w="$(mktemp -d "$PWD/skopeo-test.XXXXXX")"
		cd "$w"
		mkdir -p img/blobs/sha256
		echo berg > f && tar cf layer.tar f
		l="$(sha256sum layer.tar | cut -d' ' -f1)"; ls="$(stat -c %s layer.tar)"
		mv layer.tar "img/blobs/sha256/$l"
		printf '{"architecture":"%s","os":"linux","rootfs":{"type":"layers","diff_ids":["sha256:%s"]}}' "$arch" "$l" > c.json
		c="$(sha256sum c.json | cut -d' ' -f1)"; cs="$(stat -c %s c.json)"
		mv c.json "img/blobs/sha256/$c"
		printf '{"schemaVersion":2,"mediaType":"application/vnd.oci.image.manifest.v1+json","config":{"mediaType":"application/vnd.oci.image.config.v1+json","digest":"sha256:%s","size":%s},"layers":[{"mediaType":"application/vnd.oci.image.layer.v1.tar","digest":"sha256:%s","size":%s}]}' "$c" "$cs" "$l" "$ls" > m.json
		m="$(sha256sum m.json | cut -d' ' -f1)"; ms="$(stat -c %s m.json)"
		mv m.json "img/blobs/sha256/$m"
		printf '{"schemaVersion":2,"manifests":[{"mediaType":"application/vnd.oci.image.manifest.v1+json","digest":"sha256:%s","size":%s,"annotations":{"org.opencontainers.image.ref.name":"zoi"}}]}' "$m" "$ms" > img/index.json
		printf '{"imageLayoutVersion":"1.0.0"}' > img/oci-layout
		"$s" --insecure-policy copy oci:img:zoi dir:out
		test -f "out/$l"
		"$s" inspect --raw oci:img:zoi | grep -qF "sha256:$l"
		cd .. && rm -rf "$w"
		test -s "$ROOT/usr/share/man/man1/skopeo.1"
		test -f "$ROOT/usr/share/bash-completion/completions/skopeo"
	]=],
		opts
	)
	return true
end
