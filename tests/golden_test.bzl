"""A test that compares an asset rule's output tree with a golden tree.

The golden directory contains `structure.txt` (every expected output path,
relative to the output root, one per line, sorted) and the expected content of
every text output. Binary outputs only need to appear in `structure.txt`.
"""

_TEXT_SUFFIXES = (".json", ".kt", ".strings", ".swift", ".xml")

def _golden_test_impl(ctx):
    script = ctx.actions.declare_file(ctx.label.name + ".sh")

    actual_root = ctx.attr.root or (ctx.label.package + "/" + ctx.attr.actual.label.name)
    golden_root = ctx.attr.golden.label.package

    ctx.actions.write(
        output = script,
        is_executable = True,
        content = """#!/usr/bin/env bash
set -euo pipefail
runfiles="${{RUNFILES_DIR:-$0.runfiles}}"
base="$runfiles/${{TEST_WORKSPACE}}"
# Under bzlmod the main repository directory may be named `_main`.
[ -d "$base" ] || base="$runfiles/_main"
actual="$base/{actual}"
golden="$base/{golden}"

expected=$(cat "$golden/structure.txt")
# Runfiles entries are symlinks, so don't filter on -type f. The test
# executable itself is also in the runfiles tree.
actual_list=$(cd "$actual" && find . ! -type d ! -path './golden/*' ! -name "${{0##*/}}" | sed 's|^\\./||' | sort)
if [ "$expected" != "$actual_list" ]; then
  echo "output structure differs from the golden tree:" >&2
  diff -u <(echo "$expected") <(echo "$actual_list") >&2 || true
  exit 1
fi

while IFS= read -r file; do
  case "$file" in
    *.json)
      diff -u "$golden/$file" "$actual/$file"
      # Apple's actool rejects invalid JSON (e.g. a trailing comma), so guard it here.
      python3 -m json.tool "$actual/$file" > /dev/null
      ;;
{text_cases}
  esac
done <<< "$actual_list"
""".format(
            actual = actual_root,
            golden = golden_root,
            text_cases = "\n".join([
                "    *{}) diff -u \"$golden/$file\" \"$actual/$file\" ;;".format(suffix)
                for suffix in _TEXT_SUFFIXES
                if suffix != ".json"
            ]),
        ),
    )

    runfiles = ctx.runfiles(files = ctx.attr.actual[DefaultInfo].files.to_list())
    runfiles = runfiles.merge(ctx.runfiles(files = ctx.attr.golden[DefaultInfo].files.to_list()))
    return DefaultInfo(executable = script, runfiles = runfiles)

golden_test = rule(
    implementation = _golden_test_impl,
    attrs = {
        "actual": attr.label(
            mandatory = True,
            doc = "Asset rule whose output tree is compared.",
        ),
        "golden": attr.label(
            mandatory = True,
            doc = "Filegroup with structure.txt and the golden text files.",
        ),
        "root": attr.string(
            doc = "Output root override, relative to the workspace. Defaults to <package>/<actual target name>.",
        ),
    },
    test = True,
)
