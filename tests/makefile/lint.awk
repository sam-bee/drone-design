function report(message) {
    printf "%s:%d: %s\n", FILENAME, FNR, message
    failed = 1
}

index($0, "$@") {
    report("Do not use $@ in the Makefile.")
}

!/^\t/ {
    declaration = $0
    sub(/^ *((export|override|private)[[:blank:]]+)*/, "", declaration)
    if (declaration ~ /^define[[:blank:]]+/ || declaration ~ /^[^#:=[:space:]]+[[:blank:]]*[:?!+]*=/)
        report("Do not define top-level Makefile variables.")
}

END { exit failed }
