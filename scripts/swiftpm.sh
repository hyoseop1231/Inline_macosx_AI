#!/usr/bin/env bash
set -euo pipefail

manifest_api_dir="/Library/Developer/CommandLineTools/usr/lib/swift/pm/ManifestAPI"
developer_frameworks_dir="/Library/Developer/CommandLineTools/Library/Developer/Frameworks"

tmp_root="$(mktemp -d "${TMPDIR:-/tmp}/inlineai-spm.XXXXXX")"
overlay_yaml="$tmp_root/swift-overlay.yaml"
empty_modulemap="$tmp_root/empty.modulemap"

cleanup() {
    if [[ -d "$tmp_root" ]]; then
        find "$tmp_root" -mindepth 1 -delete 2>/dev/null || true
        rmdir "$tmp_root" 2>/dev/null || true
    fi
}
trap cleanup EXIT

cat >"$empty_modulemap" <<'EOF'
// intentionally empty
EOF

cat >"$overlay_yaml" <<EOF
{
  'version': 0,
  'case-sensitive': 'true',
  'roots': [
    {
      'name': '/Library/Developer/CommandLineTools/usr/include/swift',
      'type': 'directory',
      'contents': [
        {
          'name': 'bridging.modulemap',
          'type': 'file',
          'external-contents': '$empty_modulemap'
        }
      ]
    }
  ]
}
EOF

use_custom_libs=false
if [[ -d "$manifest_api_dir" ]]; then
    mkdir -p "$tmp_root/ManifestAPI"
    cp -R "$manifest_api_dir"/. "$tmp_root/ManifestAPI/"
    find "$tmp_root/ManifestAPI/PackageDescription.swiftmodule" -name "*private.swiftinterface" -delete 2>/dev/null || true
    use_custom_libs=true
fi

swift_with_overrides() {
    local args=(
        -Xswiftc -Xfrontend
        -Xswiftc -vfsoverlay
        -Xswiftc -Xfrontend
        -Xswiftc "$overlay_yaml"
        -Xcc -ivfsoverlay
        -Xcc "$overlay_yaml"
        -Xswiftc -F
        -Xswiftc "$developer_frameworks_dir"
        -Xlinker -F
        -Xlinker "$developer_frameworks_dir"
        -Xlinker -rpath
        -Xlinker "$developer_frameworks_dir"
    )

    if [[ "$use_custom_libs" == true ]]; then
        SWIFTPM_CUSTOM_LIBS_DIR="$tmp_root" swift "$@" "${args[@]}"
    else
        swift "$@" "${args[@]}"
    fi
}

patch_keyboardshortcuts_previews() {
    local file=".build/checkouts/KeyboardShortcuts/Sources/KeyboardShortcuts/Recorder.swift"
    if [[ ! -f "$file" ]]; then
        return
    fi
    if ! grep -q '^#Preview {' "$file"; then
        return
    fi
    if grep -q 'canImport(PreviewsMacros)' "$file"; then
        return
    fi

    perl -0777 -i -pe '
        s/\n#Preview \{/\n#if canImport(PreviewsMacros)\n#Preview {/s;
        s/\n\}\n#endif\s*$/\n}\n#endif\n#endif\n/s;
    ' "$file"
}

case "${1:-}" in
    build|test|run)
        if [[ ! -f ".build/checkouts/KeyboardShortcuts/Sources/KeyboardShortcuts/Recorder.swift" ]]; then
            swift_with_overrides package resolve >/dev/null
        fi
        patch_keyboardshortcuts_previews
        ;;
esac

swift_with_overrides "$@"
