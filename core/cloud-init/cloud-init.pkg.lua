local version = ZOI.VERSION or "26.2.1"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux and Rocky Linux build
-- it; matches Arch's sha512sums. Upstream publishes no signature.
local sha512 =
	"8524f416d1a5fe7316c5928d8e13847e3b8784bb2dec34a0a1548df01490d678a5d5c83f6c0367383a1686ed1952ed4b4301d2c11cba9eb7c83032c8b59e392e"

-- Cloud instance initialisation (the Parlex cloud image's first boot sets
-- its host name, users, SSH keys, packages and disk size from the cloud's
-- metadata), as Arch Linux builds it (meson, systemd units), for Parlex:
-- files/parlex.py is a distribution class like Arch Linux's but installing
-- packages with Zoi, Parlex joins the Arch family (whose modules apply),
-- and cloud.cfg is rendered from Arch's template naming it. With Rocky
-- Linux's /run/cloud-init tmpfiles rule. test() runs upstream's unit tests
-- as Arch Linux's check does, then checks the program, its schema
-- validation and the Parlex class.

metadata({
	name = "cloud-init",
	repo = "core",
	version = version,
	revision = "2",
	description = "Cloud instance initialisation: users, SSH keys, packages and disks from the cloud's metadata",
	website = "https://cloud-init.io/",
	git = "https://github.com/canonical/cloud-init",
	license = "GPL-3.0-only OR Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Canonical and the cloud-init contributors",
		website = "https://github.com/canonical/cloud-init",
	},
	bins = { "cloud-id", "cloud-init", "cloud-init-per" },
	backup = {
		"${usrroot}/etc/cloud/cloud.cfg",
		"${usrroot}/etc/cloud/cloud.cfg.d/05_logging.cfg",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cloud-init" },
		hints = { dnf = "cloud-init", pacman = "cloud-init", apt = "cloud-init" },
	},
	tags = { "python", "cloud", "provisioning", "systemd" },
	sources = {
		{
			url = "https://github.com/canonical/cloud-init/archive/refs/tags/" .. version .. ".tar.gz",
			name = "cloud-init-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash-completion",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					-- test() imports cloud-init, which imports them
					"zoi:@core/python/configobj",
					"zoi:@core/python/jinja2",
					"zoi:@core/python/jsonpatch",
					"zoi:@core/python/jsonschema",
					"zoi:@core/python/netifaces",
					"zoi:@core/python/oauthlib",
					"zoi:@core/python/pyserial",
					"zoi:@core/python/pyyaml",
					"zoi:@core/python/requests",
					"zoi:@core/python/typing-extensions",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			-- cloud-init's DHCP client, before the network is configured
			"zoi:@core/dhcpcd",
			"zoi:@core/python",
			"zoi:@core/python/configobj",
			"zoi:@core/python/jinja2",
			"zoi:@core/python/jsonpatch",
			"zoi:@core/python/jsonschema",
			"zoi:@core/python/netifaces",
			"zoi:@core/python/oauthlib",
			"zoi:@core/python/pyserial",
			"zoi:@core/python/pyyaml",
			"zoi:@core/python/referencing",
			"zoi:@core/python/requests",
			"zoi:@core/python/typing-extensions",
			"zoi:@core/sudo",
			"zoi:@core/systemd",
		},
		optional = {
			"zoi:@core/cloud-guest-utils: growpart, which grows the root partition to fill the disk",
		},
	},
	-- Arch Linux's checkdepends.
	test = {
		required = {
			"zoi:@core/python/referencing",
			"zoi:@core/procps-ng",
			"zoi:@core/python/httpretty",
			"zoi:@core/python/passlib",
			"zoi:@core/python/pyfakefs",
			"zoi:@core/python/pytest",
			"zoi:@core/python/pytest-mock",
			"zoi:@core/python/responses",
		},
	},
})

local src = "cloud-init-" .. version

function prepare()
	once.run("prepared", function()
		-- The Parlex distribution class, in the Arch family.
		sh.run(
			[[
			cd "$SRC"
			install -m644 "$PKGLUADIR/files/parlex.py" cloudinit/distros/parlex.py
			sed -i 's|^    "arch": \["arch"\],|    "arch": ["arch", "parlex"],|' cloudinit/distros/__init__.py
			grep -q '"arch": \["arch", "parlex"\]' cloudinit/distros/__init__.py
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dinit_system=systemd",
			"-Ddownstream_version=" .. version .. "-parlex",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	sh.run(
		[[
		# cloud.cfg from Arch Linux's template, naming Parlex.
		python3 "$SRC/tools/render-template" --variant arch --is-yaml \
			"$SRC/config/cloud.cfg.tmpl" "$ROOT/etc/cloud/cloud.cfg"
		sed -i 's|^\(\s*distro:\s*\)arch\s*$|\1parlex|' "$ROOT/etc/cloud/cloud.cfg"
		grep -Eq '^\s*distro:\s*parlex\s*$' "$ROOT/etc/cloud/cloud.cfg"
		# Its default user (the one the cloud's SSH keys go to): parlex, as
		# Parlex's cloud image names it, rather than Arch's "arch".
		sed -i -e 's|^\(    name:\s*\)arch\s*$|\1parlex|' \
			-e 's|^\(    gecos:\s*\)arch Cloud User\s*$|\1Parlex Cloud User|' "$ROOT/etc/cloud/cloud.cfg"
		grep -Eq '^    name: parlex$' "$ROOT/etc/cloud/cloud.cfg"
		grep -Eq '^    gecos: Parlex Cloud User$' "$ROOT/etc/cloud/cloud.cfg"
		# As Rocky Linux: its run and state directories.
		install -Dm644 "$PKGLUADIR/files/cloud-init.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/cloud-init.conf"
		install -d -m755 "$ROOT/var/lib/cloud"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE-Apache2.0")
	zlicense(src .. "/LICENSE-GPLv3")
end

function test()
	-- Upstream's unit tests with Arch Linux's deselections (no
	-- /etc/ca-certificates.conf, WSL and netplan cases).
	sh.run(
		[[
		cd "$SRC"
		python3 -m pytest -p no:cacheprovider \
			--deselect tests/unittests/config/test_cc_ca_certs.py::TestRemoveDefaultCaCerts::test_commands \
			--deselect tests/unittests/test_ds_identify.py::TestWSL::test_empty_cloudinitdir \
			--deselect tests/unittests/test_ds_identify.py::TestWSL::test_found_via_userdata \
			--deselect tests/unittests/config/test_schema.py::TestNetplanValidateNetworkSchema::test_network_config_schema_validation_false_when_skipped \
			--deselect 'tests/unittests/config/test_schema.py::TestNetworkSchema::test_network_schema[net_v2_complex_example]' \
			--deselect 'tests/unittests/config/test_schema.py::TestNetworkSchema::test_network_schema[net_v2_invalid_config]' \
			--deselect 'tests/unittests/config/test_schema.py::TestNetworkSchema::test_network_schema[net_v2_skipped]'
	]],
		{ SRC = src }
	)
	sh.run(
		[[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site${PYTHONPATH:+:$PYTHONPATH}"
		"$ROOT/usr/bin/cloud-init" --version 2>&1 | grep -F "$VER"
		# User data is checked against the schema.
		cat > user-data <<'YAML'
#cloud-config
hostname: parlex-test
users:
  - name: parlex
    groups: wheel
    ssh_authorized_keys: [ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExample parlex]
packages: [htop]
growpart: {mode: auto, devices: ["/"]}
YAML
		"$ROOT/usr/bin/cloud-init" schema --config-file user-data
		# The Parlex class loads, in the Arch family, installing with Zoi.
		python3 - <<'PY'
from cloudinit import distros
cls = distros.fetch("parlex")
assert "parlex" in distros.OSFAMILIES["arch"]
assert cls.package_command.__module__.endswith("parlex")
print("parlex distro:", cls)
PY
		rm -f user-data
	]],
		{ VER = version }
	)
	return true
end
