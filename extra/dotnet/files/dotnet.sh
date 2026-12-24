# .NET (@extra/dotnet:host): where the runtime is, and the global tools
# `dotnet tool install -g` puts in ~/.dotnet/tools.
[ -z "$DOTNET_ROOT" ] && export DOTNET_ROOT=/usr/share/dotnet

case ":$PATH:" in
	*":$HOME/.dotnet/tools:"*) ;;
	*) PATH="$PATH:$HOME/.dotnet/tools" ;;
esac

# Self-contained single-file programs unpack under the user's cache instead
# of the shared /var/tmp.
[ -z "$DOTNET_BUNDLE_EXTRACT_BASE_DIR" ] &&
	export DOTNET_BUNDLE_EXTRACT_BASE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/dotnet_bundle_extract"
