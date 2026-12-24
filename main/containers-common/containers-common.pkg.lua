local version = ZOI.VERSION or "0.70.0"
local sh = REQUIRE("sh")
-- container-libs (common, image and storage in one repository) publishes no
-- tarball or signature for its common/vX tags. This is GitHub's archive of
-- the common/v0.70.0 tag, pinned by hash; it matches Fedora's sources
-- (sha512). Arch Linux builds the same tag from git.
local sha512 =
	"9f42e25bdce8ffd4d377da4d4e028eda24f939f2dd56319375fee01e3c971b9a778da852579d0e216bd0f7773588ed5be8ad537218e42e624865a767185f0ec8"
-- The short-name aliases (docker.io/library/... for `podman pull alpine`):
-- the release Arch Linux ships, GitHub's archive of the v2025.03.19 tag;
-- the hash matches Arch Linux's PKGBUILD (sha512).
local shortnames_version = "2025.03.19"
local shortnames_sha512 =
	"edadadda8920ac4880f2c44f396e5d4c844bf15c964d7ef5d14c68637ac43e0df91f4efd2be747bca74bd0da959ea21cc3200ab14b2b57aba5975cff8f2fbefa"

-- The configuration podman, buildah and skopeo share, as Arch Linux packages
-- it: containers.conf, seccomp.json, registries.conf, policy.json (accept
-- anything, upstream's default), storage.conf and their manual pages, with
-- Arch Linux's defaults as drop-ins in /usr/share/containers (journald logs,
-- the nftables firewall driver, the overlay storage driver with nodev and,
-- rootful, metacopy). Images named without a registry are searched on
-- docker.io and then quay.io (Arch Linux's registries; Fedora searches its
-- own registries first). The configuration drop-in directories in
-- /etc/containers are created empty for the administrator. Podman applies
-- its AppArmor profile (containers-default) itself; the SELinux
-- policy for containers is in @core/selinux-policy.

metadata({
	name = "containers-common",
	repo = "main",
	version = version,
	revision = "1",
	description = "Configuration files and manpages for containers",
	website = "https://github.com/containers/container-libs",
	git = "https://github.com/containers/container-libs",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Containers Organization",
		website = "https://github.com/containers/container-libs",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "containers-common", pacman = "containers-common", apt = "golang-github-containers-common" },
	},
	backup = {
		"${usrroot}/etc/containers/policy.json",
	},
	tags = { "containers", "configuration" },
	sources = {
		{
			url = "https://github.com/containers/container-libs/archive/refs/tags/common/v" .. version .. ".tar.gz",
			name = "container-libs-common-v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/containers/shortnames/archive/refs/tags/v" .. shortnames_version .. ".tar.gz",
			name = "shortnames-" .. shortnames_version .. ".tar.gz",
			sha512 = shortnames_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
					"zoi:@core/patch",
					-- test() parses the configuration (tomllib)
					"zoi:@core/python",
					"zoi:@main/go-md2man",
				},
			},
		},
	},
	runtime = {
		required = {
			-- container-network-stack, as Arch Linux's depends.
			"zoi:@main/netavark",
		},
	},
})

local src = "container-libs-common-v" .. version
local shortnames = "shortnames-" .. shortnames_version
-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { SRC = src, SHORTNAMES = shortnames, VER = version },
}

function prepare()
	cmd(
		[[
		patch -d "$SRC/common" -Np1 -i "$PKGLUADIR/patches/0001-init-path-usr-lib-podman.patch"
	]],
		opts
	)
end

function build()
	-- The manual pages, as Arch Linux makes them. Of image's documents only
	-- the manual pages (.5.md) are converted: Arch Linux also turns the
	-- signature-protocols notes into a section 1 page.
	cmd(
		[[
		mkdir -p build/man1 build/man5
		cd "$SRC/common"
		for m in docs/*.md pkg/hooks/docs/*.md; do
			go-md2man -in "$m" -out "../../build/man5/$(basename "$m" .md)"
		done
		cd ../image
		for m in docs/*.5.md; do
			go-md2man -in "$m" -out "../../build/man5/$(basename "$m" .md)"
		done
		cp docs/containers-registries.conf.d.5 ../../build/man5/
		cd ..
		GOMD2MAN=go-md2man make -C storage/docs
		cp storage/docs/*.1 ../build/man1/
		cp storage/docs/*.5 ../build/man5/
	]],
		opts
	)
end

function package()
	cmd(
		[[
		# The administrator's configuration directories.
		for d in containers.conf.d certs.d oci/hooks.d networks systemd registries.conf.d registries.d; do
			install -dm755 "$ROOT/etc/containers/$d"
		done
		install -dm755 "$ROOT/var/lib/containers/sigstore" "$ROOT/usr/share/containers/systemd"
		install -Dm644 "$PKGLUADIR/files/containers-common.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/containers-common.conf"

		# The distribution's defaults (Arch Linux's).
		s="$ROOT/usr/share/containers"
		install -Dm644 "$PKGLUADIR/files/00-containers-parlex.conf" "$s/containers.conf.d/00-containers-parlex.conf"
		install -Dm644 "$PKGLUADIR/files/00-storage-parlex.conf" "$s/storage.conf.d/00-storage-parlex.conf"
		install -Dm644 "$PKGLUADIR/files/00-storage-parlex-rootful.conf" "$s/storage.rootful.conf.d/00-storage-parlex-rootful.conf"
		install -Dm644 "$PKGLUADIR/files/00-storage-parlex-rootless.conf" "$s/storage.rootless.conf.d/00-storage-parlex-rootless.conf"
		install -Dm644 "$PKGLUADIR/files/01-unqualified-search.conf" "$s/registries.conf.d/01-unqualified-search.conf"
		install -Dm644 "$SHORTNAMES/shortnames.conf" "$s/registries.conf.d/00-shortnames.conf"

		# For consumers that check which container-libs they match (as Arch).
		printf '%s\n' "$VER" > "$s/container-libs.version"

		install -Dm644 "$SRC/common/pkg/config/containers.conf" -t "$s/"
		install -Dm644 "$SRC/common/pkg/seccomp/seccomp.json" -t "$s/"
		install -Dm644 "$SRC/image/registries.conf" -t "$s/"
		install -Dm644 "$SRC/image/default-policy.json" "$s/policy.json"
		install -Dm644 "$SRC/image/default.yaml" -t "$s/registries.d/"
		# Read from /etc only by older tools (cri-o, as Arch Linux keeps it).
		install -Dm644 "$SRC/image/default-policy.json" "$ROOT/etc/containers/policy.json"
		install -Dm644 "$SRC/storage/storage.conf" -t "$s/"
	]],
		opts
	)
	zman("build/man1")
	zman("build/man5")
	zlicense(src .. "/common/LICENSE")
end

function test()
	-- The staged configuration parses (TOML and JSON) and says what the
	-- distribution needs: catatonit's path, docker.io and quay.io searched,
	-- the overlay driver, nftables and journald.
	sh.run(
		[=[
		s="$ROOT/usr/share/containers"
		python3 - "$s" <<'PY'
import json, sys, tomllib, pathlib
s = pathlib.Path(sys.argv[1])
for f in [s / "containers.conf", s / "registries.conf", s / "storage.conf",
          *s.glob("*.conf.d/*.conf"), *s.glob("storage.*.conf.d/*.conf")]:
    tomllib.loads(f.read_text())
search = tomllib.loads((s / "registries.conf.d/01-unqualified-search.conf").read_text())
assert search["unqualified-search-registries"] == ["docker.io", "quay.io"], search
aliases = tomllib.loads((s / "registries.conf.d/00-shortnames.conf").read_text())["aliases"]
assert aliases["alpine"].startswith("docker.io/"), aliases["alpine"]
conf = tomllib.loads((s / "containers.conf.d/00-containers-parlex.conf").read_text())
assert conf["network"]["firewall_driver"] == "nftables", conf
assert conf["containers"]["log_driver"] == "journald", conf
assert tomllib.loads((s / "storage.conf.d/00-storage-parlex.conf").read_text())["storage"]["driver"] == "overlay"
policy = json.loads((s / "policy.json").read_text())
assert policy["default"][0]["type"] == "insecureAcceptAnything", policy
seccomp = json.loads((s / "seccomp.json").read_text())
assert seccomp["defaultAction"] == "SCMP_ACT_ERRNO", seccomp["defaultAction"]
PY
		grep -q '^#init_path = "/usr/lib/podman/catatonit"' "$s/containers.conf"
		test "$(cat "$s/container-libs.version")" = "$VER"
		test -d "$ROOT/etc/containers/registries.conf.d"
		test -f "$ROOT/usr/share/man/man5/containers.conf.5"
		test -f "$ROOT/usr/share/man/man5/containers-registries.conf.5"
		test -f "$ROOT/usr/share/man/man5/containers-storage.conf.5"
	]=],
		{ VER = version }
	)
	return true
end
