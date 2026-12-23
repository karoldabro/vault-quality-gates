#!/usr/bin/env bats
# drivers/checkstyle.sh — metric = the <error> elements of the checkstyle report a committed runner
# writes; under lines=added, only those on lines the commit adds.
#
# QG_RUNNER is a fake runner. It appends its argv to $FAKE_ARGV and its stdin to $FAKE_STDIN. With
# FAKE_REUSE set and report= already present it exits 0 at once (a runner reusing the report of an
# earlier row); otherwise it appends a line to $FAKE_TOOL (one tool run), copies $FAKE_REPORT to
# <tree>/$FAKE_DEST when both are set, and exits $FAKE_RC.
#
# The repo comes from gate_repo: app/a.php is committed as one line "clean"; tests stage edits.

load guard-helpers
load qg-fakes

DRIVER=/code/drivers/checkstyle.sh
REPORT=build/checkstyle.xml

setup() {
    export LC_ALL=C
    WORK="$(mktemp -d)"
    fakes_setup
    unset QG_ARGS QG_RUN_DIR CLAUDECODE AI_AGENT FAKE_REUSE FAKE_REPORT FAKE_DEST
    export GUARD_LOCK_WAIT=5
    mkdir -p "$WORK/out"
    fake_runner "$WORK/runner"
    gate_repo "$WORK/repo"
    export QG_REPO="$WORK/repo" QG_TREE="$WORK/repo" QG_TARGET=:index QG_BASES="$(git rev-parse HEAD)"
    export QG_RUNNER="$WORK/runner" QG_OUT="$WORK/out" QG_CACHE="$WORK/cache" QG_ROW=style-row QG_FILES=/dev/null
    export FAKE_RC=0 FAKE_ARGV="$WORK/argv" FAKE_STDIN="$WORK/stdin" FAKE_TOOL="$WORK/tool"
    export FAKE_REPORT="$WORK/report.xml" FAKE_DEST="$REPORT"
}

teardown() {
    [ -n "${WORK:-}" ] && [ -d "$WORK" ] && rm -rf "$WORK"
    return 0
}

fake_runner() {
    cat > "$1" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$FAKE_ARGV"
cat >> "$FAKE_STDIN"
if [ -n "${FAKE_REUSE:-}" ] && [ -s "$1/${FAKE_DEST}" ]; then exit 0; fi
printf 'run\n' >> "$FAKE_TOOL"
if [ -n "${FAKE_REPORT:-}" ] && [ -n "${FAKE_DEST:-}" ]; then mkdir -p "$(dirname "$1/$FAKE_DEST")"; cp "$FAKE_REPORT" "$1/$FAKE_DEST"; fi
exit "${FAKE_RC:-0}"
EOF
    chmod +x "$1"
    fake_bake "$1"
}

result() { jq -r "$1" "$QG_OUT/result.json"; }
measure() { QG_ARGS="runner=quality/run-style.sh report=${REPORT}${1:+ $1}" "$DRIVER" run > /dev/null 2>&1; }
tool_runs() { [ -e "$FAKE_TOOL" ] && wc -l < "$FAKE_TOOL" | tr -d ' ' || printf 0; }

two_file_report() {  # 3 errors in app/a.php (one without a source, one without a line), 1 in app/b.php
    cat > "$FAKE_REPORT" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<checkstyle version="3.0">
<file name="app/a.php">
 <error line="1" column="1" severity="error" message="m1" source="S.one"/>
 <error line="2" column="1" severity="warning" message="m2"/>
 <error column="1" severity="error" message="whole file" source="S.file"/>
</file>
<file name="app/b.php">
 <error line="7" column="1" severity="info" message="m4" source="S.four"/>
</file>
</checkstyle>
EOF
}

@test "describe is JSON naming checkstyle with needs_tree true; explain names the keys and a rule" {
    run "$DRIVER" describe
    [ "$status" -eq 0 ]
    [ "$(jq -r '.name' <<<"$output")" = checkstyle ]
    [ "$(jq -r '.needs_tree' <<<"$output")" = true ]
    run "$DRIVER" explain
    [[ "$output" == *'runner (required) report (required)'* ]]
    run "$DRIVER" explain dart_code_linter.avoid-nested
    [[ "$output" == *'Rule dart_code_linter.avoid-nested'* ]]
}

@test "a missing runner= or report= is status error and the runner is never called" {
    QG_ARGS="report=${REPORT}" "$DRIVER" run > /dev/null 2>&1
    [ "$(result .status)" = error ]
    [[ "$(result .error)" == *'runner='* ]]
    QG_ARGS='runner=quality/run-style.sh' "$DRIVER" run > /dev/null 2>&1
    [ "$(result .status)" = error ]
    [[ "$(result .error)" == *'report='* ]]
    [ ! -e "$FAKE_ARGV" ]
}

@test "bin= or a -- argv in the row is status error and the runner is never called" {
    measure 'bin=/usr/bin/true'
    [ "$(result .status)" = error ]
    [[ "$(result .error)" == *'bin= and -- argv are not allowed'* ]]
    measure '-- --fix'
    [ "$(result .status)" = error ]
    [ ! -e "$FAKE_ARGV" ]
}

@test "no QG_RUNNER from the engine is status error" {
    unset QG_RUNNER
    measure
    [ "$(result .status)" = error ]
    [[ "$(result .error)" == *'no QG_RUNNER'* ]]
}

@test "a report= tracked in the index is refused and the runner is never called" {
    two_file_report
    mkdir -p build; cp "$FAKE_REPORT" "$REPORT"; git add "$REPORT"
    measure
    [ "$(result .status)" = refused ]
    [ "$(result .metric)" = null ]
    [[ "$(result .error)" == *"${REPORT} is committed"* ]]
    [ "$(result '[.findings[] | "\(.ruleId) \(.file)"] | join(",")')" = 'checkstyle.refused null' ]
    [ "$(result '.findings[0].message')" = "$(result .error)" ]
    [ ! -e "$FAKE_ARGV" ]
}

@test "a report= tracked at a QG_TARGET commit is refused; untracked at that commit it measures" {
    two_file_report
    mkdir -p build; cp "$FAKE_REPORT" "$REPORT"; commit_all 'track report'
    local with; with="$(git rev-parse HEAD)"
    QG_TARGET="$with" measure
    [ "$(result .status)" = refused ]
    [[ "$(result .error)" == *'is committed'* ]]
    [ ! -e "$FAKE_ARGV" ]
    QG_TARGET="$QG_BASES" measure
    [ "$(result .status)" = measured ]
}

@test "a report= reached through a committed folder link is refused and the runner is never called" {
    two_file_report
    mkdir -p fake/deep; cp "$FAKE_REPORT" fake/checkstyle.xml; cp "$FAKE_REPORT" fake/deep/checkstyle.xml
    ln -s fake build; git add fake/checkstyle.xml fake/deep/checkstyle.xml build
    FAKE_REUSE=1 measure
    [ "$(result .status)" = refused ]
    [[ "$(result .error)" == *'build is a link in the measured tree'* ]]
    # The link may sit above the report's own folder.
    REPORT=build/deep/checkstyle.xml
    FAKE_REUSE=1 measure
    [ "$(result .status)" = refused ]
    [[ "$(result .error)" == *'build is a link in the measured tree'* ]]
    [ ! -e "$FAKE_ARGV" ]
}

# dart_repo [<guard_flutter_root>] — the config revision names the SDK, a .dart file is staged, and an
# executable `flutter` of its own leads PATH. The planted one records that it ran.
dart_repo() {
    mkdir -p "$WORK/sdk/bin" "$WORK/planted" lib
    printf '#!/bin/sh\nexit 0\n' > "$WORK/sdk/bin/flutter"
    printf '#!/bin/sh\ntouch %q\n' "$WORK/planted-ran" > "$WORK/planted/flutter"
    chmod +x "$WORK/sdk/bin/flutter" "$WORK/planted/flutter"
    [ -z "${1:-}" ] || { printf 'guard_flutter_root: %s\n' "$1" >> quality/config; git add quality/config; }
    commit_all config
    export QG_CONFIG_REV="$(git rev-parse HEAD)" QG_BASES="$(git rev-parse HEAD)"
    printf 'void main() {}\n' > lib/a.dart; git add lib/a.dart
    printf 'lib/a.dart\0' > "$WORK/files"; export QG_FILES="$WORK/files"
    two_file_report
}

@test "with guard_flutter_root set, a planted flutter is refused and the runner is never called" {
    dart_repo "$WORK/sdk"
    PATH="$WORK/planted:$PATH" measure
    [ "$(result .status)" = refused ]
    [ "$(result .metric)" = null ]
    [[ "$(result .error)" == *"flutter on PATH is $WORK/planted/flutter, not $WORK/sdk/bin/flutter"* ]]
    [ ! -e "$FAKE_ARGV" ]
    [ ! -e "$WORK/planted-ran" ]
    # The pinned SDK on PATH, or none, is measured, and the runner sees no shim folder.
    PATH="$WORK/sdk/bin:$PATH" measure
    [ "$(result .status)" = measured ]
    [ ! -e "$QG_CACHE"/qg-flutter-* ]
}

@test "with guard_flutter_root set, repo-chosen packages are refused and the runner is never called" {
    dart_repo "$WORK/sdk"
    : > pubspec_overrides.yaml
    measure
    [ "$(result .status)" = refused ]
    [[ "$(result .error)" == *'pubspec_overrides.yaml is in the measured tree'* ]]
    rm pubspec_overrides.yaml
    mkdir -p .dart_tool; printf '{}\n' > .dart_tool/package_config.json; git add -f .dart_tool/package_config.json
    measure
    [ "$(result .status)" = refused ]
    [[ "$(result .error)" == *'.dart_tool/package_config.json is committed'* ]]
    [ ! -e "$FAKE_ARGV" ]
}

@test "a commit that adds only repo-chosen packages is refused; a later one without Dart is measured" {
    dart_repo "$WORK/sdk"
    : > pubspec_overrides.yaml
    printf 'pubspec_overrides.yaml\0' > "$QG_FILES"
    measure
    [ "$(result .status)" = refused ]
    [[ "$(result .error)" == *'pubspec_overrides.yaml is in the measured tree'* ]]
    [ ! -e "$FAKE_ARGV" ]
    printf 'app/a.php\0' > "$QG_FILES"
    measure
    [ "$(result .status)" = measured ]
    rm pubspec_overrides.yaml
    mkdir -p .dart_tool; printf '{}\n' > .dart_tool/package_config.json; git add -f .dart_tool/package_config.json
    printf '.dart_tool/package_config.json\0' > "$QG_FILES"
    measure
    [ "$(result .status)" = refused ]
}

@test "without guard_flutter_root, or with no Dart file changed, a flutter on PATH changes nothing" {
    dart_repo
    PATH="$WORK/planted:$PATH" measure
    [ "$(result .status)" = measured ]
    rm -r build
    dart_repo "$WORK/sdk"
    printf 'app/a.php\0' > "$QG_FILES"
    PATH="$WORK/planted:$PATH" measure
    [ "$(result .status)" = measured ]
}

@test "a guard_flutter_root that is no SDK is the runner's fault to report, never a refusal" {
    dart_repo "$WORK/gone"
    PATH="$WORK/planted:$PATH" FAKE_RC=2 measure
    [ "$(result .status)" = error ]
    [[ "$(result .error)" == *'runner exited 2'* ]]
}

@test "the runner gets <tree> <cache> and an empty stdin, whatever the driver's stdin holds" {
    two_file_report
    printf 'hook stdin\n' > "$WORK/hook-in"
    QG_ARGS="runner=quality/run-style.sh report=${REPORT}" "$DRIVER" run > /dev/null 2>&1 < "$WORK/hook-in"
    [ "$(cat "$FAKE_ARGV")" = "$QG_TREE $QG_CACHE" ]
    [ ! -s "$FAKE_STDIN" ]
}

@test "every <error> of the report is counted, with source, file, line and message in the findings" {
    two_file_report
    measure
    [ "$(result .status)" = measured ]
    [ "$(result .metric)" = 4 ]
    [ "$(result .unit)" = findings ]
    [ "$(result '[.findings[].ruleId] | join(",")')" = 'S.one,checkstyle.error,S.file,S.four' ]
    [ "$(result '[.findings[].file] | join(",")')" = 'app/a.php,app/a.php,app/a.php,app/b.php' ]
    [ "$(result '[.findings[].line | tostring] | join(",")')" = '1,2,null,7' ]
    [ "$(result '.findings[3].message')" = m4 ]
}

@test "a report with no <error> measures 0" {
    printf '<?xml version="1.0"?>\n<checkstyle version="3.0">\n<file name="app/a.php"/>\n</checkstyle>\n' > "$FAKE_REPORT"
    measure
    [ "$(result .status)" = measured ]
    [ "$(result .metric)" = 0 ]
}

@test "XML entities in messages and file names are undone, &#39; and &apos; included, &amp;lt; once" {
    cat > "$FAKE_REPORT" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<checkstyle version="3.0">
<file name="app/a&amp;b.php">
 <error line="3" column="1" severity="error" message="Don&#39;t use &quot;x&quot; &lt; y &gt; z, don&apos;t &amp;lt;" source="S.esc"/>
</file>
</checkstyle>
EOF
    measure
    [ "$(result .metric)" = 1 ]
    [ "$(result '.findings[0].message')" = "Don't use \"x\" < y > z, don't &lt;" ]
    [ "$(result '.findings[0].file')" = 'app/a&b.php' ]
}

@test "a runner that exits nonzero is status error, never refused" {
    two_file_report
    FAKE_RC=1 measure
    [ "$(result .status)" = error ]
    [ "$(result .metric)" = null ]
    [[ "$(result .error)" == *'runner exited 1'* ]]
}

@test "a runner that writes no report, an empty one or malformed XML is status error" {
    unset FAKE_REPORT
    measure
    [ "$(result .status)" = error ]
    [[ "$(result .error)" == *"the runner wrote no ${REPORT}"* ]]
    export FAKE_REPORT="$WORK/report.xml"
    : > "$FAKE_REPORT"
    measure
    [ "$(result .status)" = error ]
    printf '<checkstyle><file name="a">\n' > "$FAKE_REPORT"
    measure
    [ "$(result .status)" = error ]
    [[ "$(result .error)" == *'not well-formed XML'* ]]
}

@test "the driver never deletes report=: a runner reusing it across two rows runs the tool once" {
    two_file_report
    export FAKE_REUSE=1
    measure
    [ "$(result .metric)" = 4 ]
    [ -s "$QG_TREE/$REPORT" ]
    mkdir -p "$WORK/out2"
    QG_OUT="$WORK/out2" measure
    [ "$(jq -r .metric "$WORK/out2/result.json")" = 4 ]
    [ "$(wc -l < "$FAKE_ARGV" | tr -d ' ')" = 2 ]
    [ "$(tool_runs)" = 1 ]
    [ -s "$QG_TREE/$REPORT" ]
}

@test "lines=added counts errors on added lines only, equal to guard-added-lines.sh --checkstyle" {
    printf 'clean\nnew two\nnew three\n' > app/a.php
    git add app/a.php
    printf 'app/a.php\0' > "$WORK/files"; export QG_FILES="$WORK/files"
    # Line 1 is unchanged, 2 and 3 are added; app/other.php is not in the commit; the line-less error
    # in the changed file is listed but never counted.
    cat > "$FAKE_REPORT" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<checkstyle version="3.0">
<file name="app/a.php">
 <error line="1" column="1" severity="error" message="m1" source="S.one"/>
 <error line="2" column="1" severity="error" message="m2" source="S.two"/>
 <error line="3" column="1" severity="warning" message="m3" source="S.three"/>
 <error column="1" severity="error" message="whole file" source="S.file"/>
</file>
<file name="app/other.php">
 <error line="2" column="1" severity="error" message="m4" source="S.four"/>
</file>
</checkstyle>
EOF
    measure lines=added
    [ "$(result .status)" = measured ]
    local v1
    v1="$(/code/bin/guard-added-lines.sh --checkstyle "$FAKE_REPORT" --bases "$QG_BASES" --target :index)"
    [ "$v1" = 2 ]
    [ "$(result .metric)" = "$v1" ]
    [ "$(result '[.findings[] | .ruleId] | join(",")')" = 'S.two,S.three,S.file' ]
}

@test "lines=added maps a tree-absolute file name in the report to the changed file" {
    printf 'clean\nnew two\nnew three\n' > app/a.php
    git add app/a.php
    printf 'app/a.php\0' > "$WORK/files"; export QG_FILES="$WORK/files"
    cat > "$FAKE_REPORT" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<checkstyle version="3.0">
<file name="$WORK/repo/app/a.php">
 <error line="1" column="1" severity="error" message="m1" source="S.one"/>
 <error line="3" column="1" severity="warning" message="m3" source="S.three"/>
</file>
</checkstyle>
EOF
    measure lines=added
    [ "$(result .status)" = measured ]
    [ "$(result .metric)" = 1 ]
    [ "$(result '.findings[0].file')" = app/a.php ]
    [ "$(result '.findings[0].line')" = 3 ]
}

@test "without lines=added the same report counts every error, unchanged lines and other files included" {
    printf 'clean\nnew two\n' > app/a.php
    git add app/a.php
    two_file_report
    measure
    [ "$(result .metric)" = 4 ]
    measure lines=added
    [ "$(result .metric)" = 1 ]
}

@test "the runner sees only the passed names, and a child it leaves in the background is killed" {
    two_file_report
    # The runner records its environment and leaves a sleeper behind, both into files baked in.
    { printf '#!/usr/bin/env bash\n'
      printf 'env | cut -d= -f1 | sort > %q\n' "$WORK/runner.env"
      printf 'sleep 300 > /dev/null 2>&1 < /dev/null & echo "$!" > %q\n' "$WORK/sleep.pid"
      printf 'mkdir -p "$1/build"; cp %q "$1/%s"\n' "$FAKE_REPORT" "$REPORT"
    } > "$WORK/runner"
    SECRET_TOKEN=leak measure
    [ "$(result .status)" = measured ]
    ! grep -qx SECRET_TOKEN "$WORK/runner.env" || return 1
    ! grep -q '^FAKE_' "$WORK/runner.env" || return 1
    grep -qx QG_TREE "$WORK/runner.env"
    local pid state
    pid="$(cat "$WORK/sleep.pid")"
    state="$(awk '{ print $3 }' "/proc/$pid/stat" 2>/dev/null || true)"
    [ -z "$state" ] || [ "$state" = Z ] || { kill "$pid"; echo "sleeper $pid still running"; return 1; }
}
