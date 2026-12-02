#!/bin/sh
set -eu

design=$1
labels="designs/parts/$design.labels.json"
animation="formal/parts/$design.animation.scad"
stage=$(mktemp -d compiled/.export-XXXXXX)
trap 'rm -rf "$stage"' EXIT

openscad --hardwarnings --export-format asciistl -o "$stage/model.stl" "formal/parts/$design.scad"
if [ -f "$labels" ]; then
    cp "$labels" "$stage/model.labels.json"
fi
if [ -f "$animation" ]; then
    for part in body rotor; do
        openscad --hardwarnings --export-format binstl -D "export_part=\"$part\"" -o "$stage/$part.stl" "$animation"
    done
    openscad --hardwarnings -D 'export_part="metadata"' -o "$stage/rotors.echo" "$animation"
    body_name="body-$(sha256sum "$stage/body.stl" | cut -d ' ' -f 1).stl"
    rotor_name="rotor-$(sha256sum "$stage/rotor.stl" | cut -d ' ' -f 1).stl"
    {
        printf '{"body":"%s","rotor":"%s","rotors":' "$body_name" "$rotor_name"
        sed 's/^ECHO: "//; s/"$//' "$stage/rotors.echo"
        printf '}\n'
    } > "$stage/model.rotors.json"
fi

# Serialize publishers. Expose the animation manifest once both referenced meshes are in place.
exec 9<compiled
flock 9
mv "$stage/model.stl" compiled/
if [ -f "$stage/model.labels.json" ]; then
    mv "$stage/model.labels.json" compiled/
else
    rm -f compiled/model.labels.json
fi
if [ -f "$stage/model.rotors.json" ]; then
    mv "$stage/body.stl" "compiled/$body_name"
    mv "$stage/rotor.stl" "compiled/$rotor_name"
    mv "$stage/model.rotors.json" compiled/
else
    rm -f compiled/model.rotors.json
fi

# Preserve unrelated STLs while pruning old content-addressed animation meshes.
find compiled -maxdepth 1 -regextype posix-extended -type f \
    -regex 'compiled/(body|rotor)-[0-9a-f]{64}\.stl' \
    ! -name "${body_name:-}" ! -name "${rotor_name:-}" -delete
