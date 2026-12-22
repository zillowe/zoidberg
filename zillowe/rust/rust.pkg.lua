local version = ZOI.VERSION or "1.0.0"

metadata({
	name = "rust",
	repo = "zillowe",
	type = "app",
	version = version,
	revision = "4",
	description = "A Rust project template with the Zillowe conventions: rustfmt, .editorconfig, workspace lints, Justfile and CI.",
	website = "https://zillowe.qzz.io",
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
	types = { "source" },
	license = "Apache-2.0",
	platforms = { "linux-amd64", "macos" },
	tags = { "zillowe", "rust", "template" },
})

dependencies({
	runtime = {},
})

function package()
	-- Workspace root.
	zcp("${pkgluadir}/template/Cargo.toml", "${createpkgdir}/Cargo.toml")
	zcp("${pkgluadir}/template/rustfmt.toml", "${createpkgdir}/rustfmt.toml")
	zcp("${pkgluadir}/template/.editorconfig", "${createpkgdir}/.editorconfig")
	zcp("${pkgluadir}/template/Justfile", "${createpkgdir}/Justfile")
	zcp("${pkgluadir}/template/.gitignore", "${createpkgdir}/.gitignore")
	zcp("${pkgluadir}/template/.gitlab-ci.yml", "${createpkgdir}/.gitlab-ci.yml")
	zcp("${pkgluadir}/template/renovate.json", "${createpkgdir}/renovate.json")
	zcp("${pkgluadir}/template/README.md", "${createpkgdir}/README.md")
	zcp("${pkgluadir}/template/LICENSE", "${createpkgdir}/LICENSE")

	-- The crate itself.
	zcp("${pkgluadir}/template/crates/app", "${createpkgdir}/crates/app")
end

function test()
	-- A template: package() copies these files into the new project when it
	-- is staged, so the test checks them as the recipe ships them. The
	-- workspace takes its members from crates/, where the app crate is.
	cmd(
		[[
		t="$PKGLUADIR/template"
		for f in Cargo.toml rustfmt.toml .editorconfig Justfile .gitignore .gitlab-ci.yml \
			renovate.json README.md LICENSE; do
			test -s "$t/$f" || { echo "template is missing $f" >&2; exit 1; }
		done
		grep -qx '\[workspace\]' "$t/Cargo.toml"
		grep -qx 'members = \["crates/\*"\]' "$t/Cargo.toml"
		test -f "$t/crates/app/Cargo.toml"
	]],
		{ check = true }
	)
	return true
end
