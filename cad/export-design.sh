#!/bin/sh
set -eu

design=$1
labels="designs/parts/$design.labels.json"
stage=$(mktemp -d compiled/.export-XXXXXX)
trap 'rm -rf "$stage"' EXIT

openscad --hardwarnings --export-format asciistl -o "$stage/model.stl" "formal/parts/$design.scad"
if [ -f "$labels" ]; then
    cp "$labels" "$stage/model.labels.json"
fi

# Serialize publishers so concurrent exports cannot mix the model and labels.
exec 9<compiled
flock 9
mv "$stage/model.stl" compiled/
if [ -f "$stage/model.labels.json" ]; then
    mv "$stage/model.labels.json" compiled/
else
    rm -f compiled/model.labels.json
fi
