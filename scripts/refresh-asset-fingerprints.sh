#!/usr/bin/env bash
set -euo pipefail

public_dir="${1:-public}"
public_dir="$(cd "$public_dir" && pwd)"

for required_command in awk find grep base64; do
    if ! command -v "$required_command" >/dev/null 2>&1; then
        printf 'Required command not found: %s\n' "$required_command" >&2
        exit 1
    fi
done
if ! command -v sha256sum >/dev/null 2>&1 && ! command -v shasum >/dev/null 2>&1; then
    echo "Required command not found: sha256sum or shasum" >&2
    exit 1
fi

work_dir="$(mktemp -d)"
cleanup() {
    rm -rf "$work_dir"
    if [ -n "${temp_html:-}" ] && [ -f "$temp_html" ]; then
        rm -f "$temp_html"
    fi
}
trap cleanup EXIT
mapping_file="$work_dir/asset-mappings.tsv"
: > "$mapping_file"

html_files=()
while IFS= read -r -d '' html_file; do
    html_files+=("$html_file")
done < <(find "$public_dir" -type f -name '*.html' -print0)

seen_urls=()

sha256_hex() {
    local file="$1"
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$file" | awk '{print $1}'
    else
        shasum -a 256 "$file" | awk '{print $1}'
    fi
}

sha256_base64() {
    local hex_digest="$1"
    local escaped_bytes
    escaped_bytes="$(printf '%s\n' "$hex_digest" | awk '
        {
            hex = tolower($0)
            for (i = 1; i <= length(hex); i += 2) {
                high = index("0123456789abcdef", substr(hex, i, 1)) - 1
                low = index("0123456789abcdef", substr(hex, i + 1, 1)) - 1
                printf "\\%03o", high * 16 + low
            }
        }
    ')"
    printf '%b' "$escaped_bytes" | base64 | tr -d '\r\n'
}

collect_asset_references() {
    local kind="$1"
    local tag_name="$2"
    local directory="$3"
    local extension="$4"
    local url_regex="$5"
    local found=0
    local html_file tags urls url seen_url origin asset_url_path asset_path
    local digest integrity filename new_asset_path new_url

    for html_file in "${html_files[@]}"; do
        tags="$(grep -Eio "<${tag_name}[[:space:]][^>]*>" "$html_file" || true)"
        [ -n "$tags" ] || continue
        urls="$(printf '%s\n' "$tags" | grep -Eio "$url_regex" || true)"

        while IFS= read -r url; do
            [ -n "$url" ] || continue

            local already_seen=false
            for seen_url in "${seen_urls[@]}"; do
                if [ "$seen_url" = "$url" ]; then
                    already_seen=true
                    break
                fi
            done
            [ "$already_seen" = false ] || continue

            origin=""
            asset_url_path="$url"
            if [[ "$url" =~ ^(https?://[^/]+)(/assets/.*)$ ]]; then
                origin="${BASH_REMATCH[1]}"
                asset_url_path="${BASH_REMATCH[2]}"
            fi

            asset_path="$public_dir$asset_url_path"
            if [ ! -f "$asset_path" ]; then
                printf '%s referenced by generated HTML was not found: %s\n' "$kind" "$asset_path" >&2
                exit 1
            fi

            digest="$(sha256_hex "$asset_path")"
            integrity="sha256-$(sha256_base64 "$digest")"
            filename="main.min.${digest}.${extension}"
            new_asset_path="$(dirname "$asset_path")/$filename"
            if [ "$asset_path" != "$new_asset_path" ]; then
                mv "$asset_path" "$new_asset_path"
            fi

            new_url="${origin}/assets/${directory}/${filename}"
            printf '%s\t%s\t%s\t%s\n' "$tag_name" "$url" "$new_url" "$integrity" >> "$mapping_file"
            seen_urls+=("$url")
            found=$((found + 1))
        done <<< "$urls"
    done

    if [ "$found" -eq 0 ]; then
        printf 'No fingerprinted %s references found in %s\n' "$kind" "$public_dir" >&2
        exit 1
    fi
}

collect_asset_references \
    stylesheet link css css \
    '(https?://[^/[:space:]<>]+)?/assets/css/main\.min\.[a-fA-F0-9]{64}\.css'
collect_asset_references \
    script script js js \
    '(https?://[^/[:space:]<>]+)?/assets/js/main\.min\.[a-fA-F0-9]{64}\.js'

for html_file in "${html_files[@]}"; do
    should_update=false
    while IFS=$'\t' read -r _ old_url _ _; do
        if grep -Fq -- "$old_url" "$html_file"; then
            should_update=true
            break
        fi
    done < "$mapping_file"
    [ "$should_update" = true ] || continue

    trailing_newline=no
    last_byte="$(tail -c 1 "$html_file" | od -An -t x1 | tr -d '[:space:]')"
    [ "$last_byte" = "0a" ] && trailing_newline=yes

    temp_html="$(mktemp "${html_file}.tmp.XXXXXX")"
    cp -p "$html_file" "$temp_html"
    awk -v mapping_file="$mapping_file" -v trailing_newline="$trailing_newline" '
        function update_tag(tag, old_url, new_url, integrity,    position, lower_tag, attr_start, attr_length, value_start, quote, close_offset, value_end) {
            position = index(tag, old_url)
            if (position == 0) return tag
            tag = substr(tag, 1, position - 1) new_url substr(tag, position + length(old_url))

            lower_tag = tolower(tag)
            if (match(lower_tag, /[[:space:]]integrity[[:space:]]*=/)) {
                attr_start = RSTART
                attr_length = RLENGTH
                value_start = attr_start + attr_length
                while (substr(tag, value_start, 1) ~ /[[:space:]]/) value_start++

                quote = substr(tag, value_start, 1)
                if (quote == "\"" || quote == sprintf("%c", 39)) {
                    close_offset = index(substr(tag, value_start + 1), quote)
                    if (close_offset > 0) {
                        value_end = value_start + close_offset
                        tag = substr(tag, 1, value_start) integrity substr(tag, value_end)
                    }
                } else {
                    value_end = value_start
                    while (value_end <= length(tag) && substr(tag, value_end, 1) !~ /[[:space:] >]/) value_end++
                    tag = substr(tag, 1, value_start - 1) integrity substr(tag, value_end)
                }
            }
            return tag
        }

        function update_tags(text, tag_name, old_url, new_url, integrity,    result, lower_text, search_position, relative_position, start_position, after_name, end_relative, end_position, tag) {
            result = ""
            lower_text = tolower(text)
            search_position = 1

            while (search_position <= length(text)) {
                relative_position = index(substr(lower_text, search_position), "<" tag_name)
                if (relative_position == 0) {
                    result = result substr(text, search_position)
                    break
                }

                start_position = search_position + relative_position - 1
                after_name = substr(lower_text, start_position + 1 + length(tag_name), 1)
                if (after_name !~ /[[:space:]>/]/) {
                    result = result substr(text, search_position, start_position - search_position + 1)
                    search_position = start_position + 1
                    continue
                }

                end_relative = index(substr(text, start_position), ">")
                if (end_relative == 0) {
                    result = result substr(text, search_position)
                    break
                }
                end_position = start_position + end_relative - 1
                result = result substr(text, search_position, start_position - search_position)
                tag = substr(text, start_position, end_position - start_position + 1)
                if (index(tag, old_url) > 0) tag = update_tag(tag, old_url, new_url, integrity)
                result = result tag
                search_position = end_position + 1
            }
            return result
        }

        BEGIN {
            while ((getline row < mapping_file) > 0) {
                count = split(row, fields, "\t")
                if (count == 4) {
                    map_count++
                    tag_names[map_count] = fields[1]
                    old_urls[map_count] = fields[2]
                    new_urls[map_count] = fields[3]
                    integrities[map_count] = fields[4]
                }
            }
            close(mapping_file)
        }

        {
            if (NR > 1) content = content "\n"
            content = content $0
        }

        END {
            for (i = 1; i <= map_count; i++) {
                content = update_tags(content, tag_names[i], old_urls[i], new_urls[i], integrities[i])
            }
            if (trailing_newline == "yes") content = content "\n"
            printf "%s", content
        }
    ' "$html_file" > "$temp_html"
    mv "$temp_html" "$html_file"
done

printf 'Asset fingerprints refreshed under %s\n' "$public_dir"
