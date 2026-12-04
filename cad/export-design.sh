#!/bin/sh
set -eu

design=$1
labels="designs/parts/$design.labels.json"
animation="formal/parts/$design.animation.scad"
mass="formal/parts/$design.mass.scad"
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
    components_name=""
    if grep -q '"components"' "$animation"; then
        openscad --hardwarnings --export-format binstl -D 'export_part="components"' -o "$stage/components.stl" "$animation"
        components_name="components-$(sha256sum "$stage/components.stl" | cut -d ' ' -f 1).stl"
    fi
    openscad --hardwarnings -D 'export_part="metadata"' -o "$stage/rotors.echo" "$animation"
    body_name="body-$(sha256sum "$stage/body.stl" | cut -d ' ' -f 1).stl"
    rotor_name="rotor-$(sha256sum "$stage/rotor.stl" | cut -d ' ' -f 1).stl"
    {
        printf '{"body":"%s",' "$body_name"
        if [ -n "$components_name" ]; then
            printf '"components":"%s",' "$components_name"
        fi
        printf '"rotor":"%s","rotors":' "$rotor_name"
        sed 's/^ECHO: "//; s/"$//' "$stage/rotors.echo"
        printf '}\n'
    } > "$stage/model.rotors.json"
fi
if [ -f "$mass" ]; then
    openscad --hardwarnings -D 'export_part="metadata"' -o "$stage/mass.echo" "$mass"
    sed 's/^ECHO: "//; s/"$//' "$stage/mass.echo" > "$stage/mass.tsv"
    cp "$stage/mass.tsv" "$stage/mass-all.tsv"
    awk -F '\t' '$1 == "airframe" || $1 == "part" { print $2 }' "$stage/mass.tsv" | while IFS= read -r part; do
        openscad --hardwarnings --export-format asciistl -D "export_part=\"$part\"" -o "$stage/mass-$part.stl" "$mass"
        awk -v part="$part" -f cad/mesh-moments.awk "$stage/mass-$part.stl" >> "$stage/mass-all.tsv"
    done
    awk -f cad/assemble-mass.awk "$stage/mass-all.tsv" > "$stage/model.mass.json"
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
    if [ -n "${components_name:-}" ]; then
        mv "$stage/components.stl" "compiled/$components_name"
    fi
    mv "$stage/rotor.stl" "compiled/$rotor_name"
    mv "$stage/model.rotors.json" compiled/
else
    rm -f compiled/model.rotors.json
fi
if [ -f "$stage/model.mass.json" ]; then
    mv "$stage/model.mass.json" compiled/
else
    rm -f compiled/model.mass.json
fi

# Preserve unrelated STLs while pruning old content-addressed animation meshes.
find compiled -maxdepth 1 -regextype posix-extended -type f \
    -regex 'compiled/(body|components|rotor)-[0-9a-f]{64}\.stl' \
    ! -name "${body_name:-}" ! -name "${components_name:-}" ! -name "${rotor_name:-}" -delete
