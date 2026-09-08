#!/bin/bash
set -euo pipefail

# Merge shared overrides into the image's own configuration, keeping its
# release-specific JVM/cache settings. Save defaults once so restarts do not
# accumulate overrides or retain settings removed from the shared file.
role=${1:?Expected fe or be}
config=${2:?Expected image configuration path}
overrides=${3:?Expected shared overrides path}
case "$role" in
    fe|be) ;;
    *) echo "Unknown node role: $role" >&2; exit 1 ;;
esac

defaults="${config}.image-defaults"
if [[ ! -f "$defaults" ]]; then
    cp "$config" "$defaults"
fi
rendered=$(mktemp "${config}.XXXXXX")
trap 'rm -f "$rendered"' EXIT

# Remove overridden keys first: do not depend on how a release handles
# duplicate properties. Preserve comments and all other image defaults.
awk -F= '
    function key() { k = $1; gsub(/^[ \t]+|[ \t]+$/, "", k); return k }
    FILENAME == ARGV[1] {
        if ($0 !~ /^[ \t]*#/ && NF > 1) overridden[key()] = 1
        next
    }
    $0 ~ /^[ \t]*#/ || !(key() in overridden) { print }
' "$overrides" "$defaults" > "$rendered"
printf '\n' >> "$rendered"
cat "$overrides" >> "$rendered"

if [[ "$role" == fe ]]; then
    heap=${FE_HEAP_SIZE:-4g}
    if [[ ! "$heap" =~ ^[1-9][0-9]*[mMgG]$ ]]; then
        echo "FE_HEAP_SIZE must be a positive size such as 512m or 4g" >&2
        exit 1
    fi
    # Older images use JAVA_OPTS_FOR_JDK_11; newer images use JAVA_OPTS.
    # Retain the release's GC, module access, and security options in both.
    sed -E -i "/^[[:space:]]*JAVA_OPTS[^=]*=/s/-Xmx[0-9]+[kKmMgG]/-Xmx${heap}/g" "$rendered"
elif [[ -n "${BE_MEM_LIMIT:-}" ]]; then
    if [[ ! "$BE_MEM_LIMIT" =~ ^[1-9][0-9]*([kKmMgGtT][bB]?|%)?$ ]]; then
        echo "BE_MEM_LIMIT must be a positive size or percentage" >&2
        exit 1
    fi
    sed -E -i "s/^[[:space:]]*mem_limit[[:space:]]*=.*/mem_limit = ${BE_MEM_LIMIT}/" "$rendered"
fi

chmod --reference="$config" "$rendered"
mv "$rendered" "$config"
