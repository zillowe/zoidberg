-- Perl modules built with ExtUtils::MakeMaker (Makefile.PL), from the source
-- tree `dir`, into the vendor directories as Arch Linux installs them.
local sh = REQUIRE("sh")
local M = {}

--- Configures (answering prompts with their defaults) and builds.
function M.build(dir)
	sh.run(
		[[
		cd "$DIR"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		{ DIR = dir }
	)
end

--- Installs into the staged root, without the build host's bookkeeping files
--- (perllocal.pod, .packlist) or the empty directories they leave.
function M.install(dir)
	sh.run(
		[[
		make -C "$DIR" install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
		find "$ROOT" -depth -type d -empty -delete
	]],
		{ DIR = dir }
	)
end

--- Loads each of `modules` (Foo::Bar) from the staged vendor directories.
function M.test_load(modules)
	sh.run(
		[[
		for module in $MODULES; do
			perl -I"$ROOT/usr/share/perl5/vendor_perl" -I"$ROOT/usr/lib/perl5/vendor_perl" -M"$module" -e 1
		done
	]],
		{ MODULES = table.concat(modules, " ") }
	)
end

return M
