local version = ZOI.VERSION or "0.38.2"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- The PyPI sdist; the hash is PyPI's published sha256 (its JSON API).
-- PyPI sdists are not PGP-signed (Arch Linux builds the git tag).
local sha256 = "6881ec26660c130c5ecd996ac6f6b03939dd574198f50773f2508b81a68e0daf"

-- Scour, the SVG scrubber that cleans and optimizes SVG files, as Arch
-- Linux's scour (a Python module and the scour program). Inkscape saves
-- "Optimized SVG" through it. Arch Linux runs no tests; test() scrubs a
-- file with the staged program.

metadata({
	name = "scour",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "An SVG scrubber",
	website = "https://github.com/scour-project/scour",
	git = "https://github.com/scour-project/scour",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jeff Schiller, Louis Simard and the Scour contributors",
		website = "https://github.com/scour-project/scour",
	},
	bins = { "scour" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "scour", pacman = "scour", apt = "scour" },
	},
	tags = { "python", "svg", "optimizer", "cli" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/s/scour/scour-" .. version .. ".tar.gz",
			sha256 = sha256,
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
			"zoi:@core/python/six",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/python/six",
		},
	},
})

local src = "scour-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	-- The sdist has no license file: scour.py starts with the copyright and
	-- license notice.
	sh.run([[sed -n '/^#  Scour$/,/^#   limitations under the License\.$/p' "$SRC/scour/scour.py" > LICENSE
		grep -q 'Apache License, Version 2.0' LICENSE]], { SRC = src })
	zlicense("LICENSE")
end

function test()
	-- The staged program scrubs an SVG: comments and editor metadata are
	-- removed, the drawing stays.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cat > in.svg <<'EOF'
<?xml version="1.0"?>
<!-- a comment -->
<svg xmlns="http://www.w3.org/2000/svg" xmlns:inkscape="http://www.inkscape.org/namespaces/inkscape" width="10" height="10">
  <g inkscape:label="Layer 1"><rect x="0.000" y="0.000" width="10.000" height="10.000" style="fill:#ff0000"/></g>
</svg>
EOF
		PYTHONPATH="$site" "$ROOT/usr/bin/scour" --version | grep -qx "$VER"
		PYTHONPATH="$site" "$ROOT/usr/bin/scour" -i in.svg -o out.svg --enable-comment-stripping \
			--remove-metadata --strip-xml-prolog
		grep -q '<rect' out.svg
		! grep -q 'a comment' out.svg
		! grep -q 'inkscape:label' out.svg
	]=],
		{ VER = version }
	)
	return true
end
