#!/usr/bin/env bash
# md-table-compact.sh
# 지정한 디렉터리(기본: 현재 디렉터리)와 하위 모든 .md 파일의 표 셀 padding 공백을 압축 스타일로 정리한다.
# 사용법: ./md-table-compact.sh [경로]
# 예시:   ./md-table-compact.sh ./docs
# 주의: 코드블록(```/~~~) 안의 표는 건드리지 않음.

set -euo pipefail

target_dir="${1:-.}"
if [[ ! -d "$target_dir" ]]; then
    echo "경로를 찾을 수 없거나 디렉터리가 아닙니다: $target_dir" >&2
    exit 1
fi

AWK_SCRIPT='
function ltrim(s) { sub(/^[[:space:]]+/, "", s); return s }
function rtrim(s) { sub(/[[:space:]]+$/, "", s); return s }
function trim(s)  { return ltrim(rtrim(s)) }

function is_table_row(line,    t) {
    t = trim(line)
    return (length(t) >= 2 && substr(t, 1, 1) == "|" && substr(t, length(t), 1) == "|")
}

function safe_split(s, arr,    i, n, len, c, cell, count) {
    len = length(s)
    cell = ""
    count = 0
    i = 1
    while (i <= len) {
        c = substr(s, i, 1)
        if (c == "\\" && i < len && substr(s, i + 1, 1) == "|") {
            cell = cell "\\|"
            i += 2
            continue
        }
        if (c == "|") {
            count++
            arr[count] = cell
            cell = ""
            i++
            continue
        }
        cell = cell c
        i++
    }
    count++
    arr[count] = cell
    return count
}

function is_table_separator(line,    t, inner, parts, n, i, cell) {
    if (!is_table_row(line)) return 0
    t = trim(line)
    inner = substr(t, 2, length(t) - 2)
    n = safe_split(inner, parts)
    for (i = 1; i <= n; i++) {
        cell = trim(parts[i])
        if (cell == "") return 0
        if (cell !~ /^:?-+:?$/) return 0
    }
    return 1
}

function format_separator_cell(cell,    left, right) {
    left  = (substr(cell, 1, 1) == ":")
    right = (substr(cell, length(cell), 1) == ":")
    if (left && right) return ":---:"
    if (left)          return ":---"
    if (right)         return "---:"
    return "---"
}

function format_table_row(line, is_sep,    t, inner, parts, n, i, cell, out) {
    t = trim(line)
    inner = substr(t, 2, length(t) - 2)
    n = safe_split(inner, parts)
    out = ""
    for (i = 1; i <= n; i++) {
        cell = trim(parts[i])
        if (is_sep) cell = format_separator_cell(cell)
        if (i == 1) out = cell
        else out = out " | " cell
    }
    return "| " out " |"
}

BEGIN { in_code = 0 }
{
    line = $0
    if (line ~ /^[[:space:]]*(```|~~~)/) {
        in_code = 1 - in_code
        print line
        next
    }
    if (!in_code && is_table_row(line)) {
        is_sep = is_table_separator(line)
        print format_table_row(line, is_sep)
    } else {
        print line
    }
}
'

changed_count=0

while IFS= read -r -d '' file; do
    tmpfile=$(mktemp)
    awk "$AWK_SCRIPT" "$file" > "$tmpfile"
    if ! cmp -s "$file" "$tmpfile"; then
        mv "$tmpfile" "$file"
        echo "Formatted: $file"
        changed_count=$((changed_count + 1))
    else
        rm -f "$tmpfile"
    fi
done < <(find "$target_dir" -type f -name '*.md' -print0)

echo
echo "Done. $changed_count file(s) modified."
