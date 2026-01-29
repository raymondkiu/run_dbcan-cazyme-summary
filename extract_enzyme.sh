#!/bin/bash

###############################################################################
# extract_cazyme.sh
#
# Modes:
# 1) Extraction mode:
#    Extract CAZyme families from dbCAN overview.tsv
#
# 2) Matrix mode (-m):
#    Combine multiple files (2 columns) into a presence/absence matrix
#
# Output formats:
#  Extraction:
#    column 6 (# of tools)    column 7 (CAZyme family)
#
#  Matrix:
#    Sample    GH1    GH2    GH3 ...
#
# Usage:
#   Extraction:
#     ./extract_cazyme.sh [-s] <overview.tsv> [GH,GT,PL,CE,AA,CBM]
#
#   Matrix:
#     ./extract_cazyme.sh -m <file1> <file2> ...
#
###############################################################################

SPLIT_LINES=0
MATRIX_MODE=0

# Parse options
while getopts ":sm" opt; do
  case $opt in
    s) SPLIT_LINES=1 ;;
    m) MATRIX_MODE=1 ;;
    *)
      echo "Invalid option"
      exit 1
      ;;
  esac
done
shift $((OPTIND -1))

###############################################################################
# MATRIX MODE
###############################################################################
if [[ $MATRIX_MODE -eq 1 ]]; then
    if [[ $# -lt 1 ]]; then
        echo "Matrix mode requires at least one input file"
        exit 1
    fi

    awk '
    {
        file = FILENAME
        sub(/^.*\//, "", file)
        sub(/\..*/, "", file)

        enzyme = $2
        present[file, enzyme] = 1
        enzymes[enzyme] = 1
        samples[file] = 1
    }
    END {
        # sort enzymes
        n = asorti(enzymes, enz)
        m = asorti(samples, sam)

        # header
        printf "Sample"
        for (i=1; i<=n; i++) printf "\t%s", enz[i]
        printf "\n"

        # rows
        for (i=1; i<=m; i++) {
            s = sam[i]
            printf "%s", s
            for (j=1; j<=n; j++) {
                e = enz[j]
                if ((s,e) in present) printf "\t1"
                else printf "\t0"
            }
            printf "\n"
        }
    }' "$@"

    exit 0
fi

###############################################################################
# EXTRACTION MODE
###############################################################################

if [[ $# -lt 1 ]]; then
    echo "Usage:"
    echo "  ./extract_cazyme.sh [-s] <overview.tsv> [GH,GT,PL,CE,AA,CBM]"
    echo "  ./extract_cazyme.sh -m <file1> <file2> ..."
    exit 1
fi

INPUT="$1"
shift
FILTERS="$1"

awk -F'\t' -v split_lines="$SPLIT_LINES" -v filters="$FILTERS" '
BEGIN {
    if (filters != "") {
        split(filters, f, ",")
        for (i in f) keep[f[i]] = 1
        use_filter = 1
    }
}
{
    if (NF < 7) next
    if ($6 !~ /^[0-9]+$/ || $6 < 2) next
    if ($7 == "-" || $7 == "") next

    tools = $6
    fam = $7

    gsub(/\(.+?\)/, "", fam)
    gsub(/_e[0-9]+/, "", fam)

    n = split(fam, a, /[+|;]/)

    outn = 0
    for (i=1; i<=n; i++) {
        gsub(/_.*/, "", a[i])
        gsub(/^[ \t]+|[ \t]+$/, "", a[i])
        if (use_filter) {
            for (k in keep)
                if (a[i] ~ "^" k) out[++outn] = a[i]
        } else out[++outn] = a[i]
    }

    if (outn == 0) next

    if (!split_lines) {
        line = out[1]
        for (i=2; i<=outn; i++) line = line "|" out[i]
        print tools "\t" line
    } else {
        for (i=1; i<=outn; i++) print tools "\t" out[i]
    }
}' "$INPUT"
