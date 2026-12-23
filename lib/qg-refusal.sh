#!/usr/bin/env bash
# The refusal a person or an agent reads when a commit or push is refused. Sourced by
# lib/guard-metrics.sh; defines functions only.
#
# Order: one summary line per failing row; at commit, the rows that could not run, which refuse
# nothing there; a first line saying nothing in the code was measured when no failing row was
# measured; per row its `why`, the reproduce command and `qg explain`; the findings; each distinct
# output tail once, naming its rows; how to pass. The text is capped at QG_REFUSAL_MAX characters
# (the agent factory keeps the last 4000) and written whole to
# <git-common-dir>/qg-last/REFUSAL.txt, which `qg last` prints.
#
# A failing row is a `worse` row and, on a push, an `unmeasurable` row. At commit an `unmeasurable`
# row is a broken check to repair: lib/guard-commit.sh prints it as a warning and passes.

QG_REFUSAL_MAX=3500

# Gate rows the engine adds itself; they have no checks.tsv row to take a why from.
declare -gA QG_BUILTIN_WHY=(
    [baseline-loosened]='quality/baseline.tsv only gets tighter; a looser value hides a regression'
    [gate-config-deleted]='the gate configuration may not be deleted'
    [gate-config-changed]='a repo driver or quality/config judges the next commit, so a human decides each change'
    [gate-config-invalid]='a checks.tsv that does not load would leave every later commit unmeasured'
)

# qg_utf8_trim <text> -> the text without a trailing partial UTF-8 character. Under LC_ALL=C a cut
# counts bytes and can split one; at worst this drops the last whole character too.
qg_utf8_trim() {
    local s="$1" b
    while [ -n "$s" ]; do
        b="$(printf '%d' "'${s: -1}")"; [ "$b" -lt 0 ] && b=$((b + 256))
        if [ "$b" -ge 128 ] && [ "$b" -lt 192 ]; then s="${s:0:${#s}-1}"; continue; fi
        [ "$b" -ge 192 ] && s="${s:0:${#s}-1}"
        break
    done
    printf '%s' "$s"
}

qg_agent() { [ -n "${CLAUDECODE+set}" ] || [ -n "${AI_AGENT+set}" ]; }

# qg_refusal_why <id> -> the row's why, from the loaded rows or the built-in list.
qg_refusal_why() {
    local r
    [ -n "${QG_BUILTIN_WHY[$1]:-}" ] && { printf '%s' "${QG_BUILTIN_WHY[$1]}"; return; }
    for r in "${GUARD_ROWS[@]:-}"; do
        [ "$(guard_row_field "$r" id)" = "$1" ] && { guard_row_field "$r" why; return; }
    done
    printf '%s' "$GUARD_WHY_FALLBACK"
}

qg_refusal_driver() {
    local r
    for r in "${GUARD_ROWS[@]:-}"; do
        [ "$(guard_row_field "$r" id)" = "$1" ] && { guard_row_field "$r" driver; return; }
    done
    printf 'gate'
}

# qg_unmeasured_line <id> <reason> -> the line of a row that could not run, without a newline. A
# push refusal, a commit refusal and the commit gate's warning print it in this one shape.
qg_unmeasured_line() { printf '  %-24s could not run: %s' "$1" "$2"; }

# What a row that could not run means at commit, printed under those rows.
QG_UNMEASURED_NOTE='These rows judged nothing and refuse nothing at commit. Repair each check: qg explain <id>.'

# qg_print_refusal <commit|push> <ref or -> <findings text> -> the refusal on stderr; exit 0.
qg_print_refusal() {
    local event="$1" ref="$2" findings="$3" line id value base status detail out='' n=0 measured=0
    local common last tails='' refopt='' qg unrun=''
    common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)"
    last="${common}/qg-last"
    qg="$(readlink -f "${GUARD_LIB_DIR}/../bin")/qg"
    [ "$event" = push ] && [ "$ref" != '-' ] && refopt=" --ref ${ref}"
    local -a ids=()
    for line in "${GUARD_RESULTS[@]:-}"; do
        IFS='|' read -r id value base status detail <<<"$line"
        case "${event}:${status}" in
            *:worse)             ids+=("$id"); measured=1
                                 # No value: the driver refused the change instead of measuring it.
                                 if [ "$value" = - ]; then out+="$(printf '  %-24s worse: refused by the check itself (%s)' "$id" "$detail")"$'\n'
                                 else out+="$(printf '  %-24s worse: measured %s (%s)' "$id" "$value" "$detail")"$'\n'; fi ;;
            # Listed apart and kept out of ids: no why, no reproduce command, no output tail.
            commit:unmeasurable) unrun+="$(qg_unmeasured_line "$id" "$detail")"$'\n' ;;
            *:unmeasurable)      ids+=("$id")
                                 out+="$(qg_unmeasured_line "$id" "$detail")"$'\n' ;;
        esac
    done
    [ "${#ids[@]}" -gt 0 ] || return 0
    local head
    if [ "$event" = push ] && [ "$ref" = '-' ]; then head='vault-guard: the push gate failed (run by hand, every push row)'
    elif [ "$event" = push ]; then head="vault-guard: push refused to ${ref}"
    elif [ "$ref" != '-' ] && [ "$ref" != ':index' ]; then head="vault-guard: commit ${ref:0:12} was refused (guard.sh verify)"
    else head='vault-guard: the staged commit was refused'; fi
    # `verify` judges a commit, not the index: reproduce that commit, never the staged content.
    local verify_of=''
    [ "$event" = commit ] && [ "$ref" != '-' ] && [ "$ref" != ':index' ] && verify_of="${ref:0:12}"
    out="${head}"$'\n\n'"${out}"
    [ -z "$unrun" ] || out+=$'\n''Could not run:'$'\n'"${unrun}${QG_UNMEASURED_NOTE}"$'\n'
    [ "$measured" -eq 1 ] || out+=$'\n''Nothing in your code was measured: every failing row could not run. The cause is the'$'\n''environment or a tool, not your change; the output below says what failed.'$'\n'

    for id in "${ids[@]}"; do
        out+=$'\n'"${id} ($(qg_refusal_driver "$id"))"$'\n'
        out+="  why:       $(qg_refusal_why "$id")"$'\n'
        [ -n "${QG_BUILTIN_WHY[$id]:-}" ] || {
            if [ -n "$verify_of" ]; then out+="  reproduce: qg verify ${verify_of}^!"$'\n'
            else out+="  reproduce: qg run ${event}${refopt} --only ${id}"$'\n'; fi
            out+="  details:   qg explain ${id}"$'\n'
        }
    done
    case " ${ids[*]} " in *' baseline-loosened '*|*' gate-config-deleted '*)
        out+=$'\n''Restore them: git checkout HEAD -- quality/baseline.tsv quality/checks.tsv quality/rules.tsv. A tighter baseline value is allowed; a looser one never.'$'\n' ;;
    esac
    [ -z "$findings" ] || out+=$'\n''Findings:'$'\n'"${findings}"$'\n'

    # Each distinct output tail once, naming every row that printed it.
    local -A tail_rows=() tail_text=()
    local key t
    for id in "${ids[@]}"; do
        [ -s "${last}/${id}/output.txt" ] || continue
        t="$(cat "${last}/${id}/output.txt")"
        key="$(printf '%s' "$t" | cksum | cut -d' ' -f1)"
        tail_text[$key]="$t"
        tail_rows[$key]+="${tail_rows[$key]:+, }${id}"
    done
    local -a keys=()
    mapfile -t keys < <(printf '%s\n' "${!tail_rows[@]}" | sort)
    for key in "${keys[@]}"; do
        [ -n "$key" ] || continue
        tails+=$'\n'"Output of ${tail_rows[$key]} (last lines):"$'\n'"$(printf '%s\n' "${tail_text[$key]}" | sed 's/^/  | /')"$'\n'
    done
    out+="$tails"

    # The footer is never cut: a reader who sees nothing else must still learn how to pass.
    local foot again='commit again'
    [ "$event" = push ] && again='commit, and push again'
    foot=$'\n''How to pass:'$'\n'
    if [ "$measured" -eq 1 ]; then foot+="  1. Fix what is listed above in the code, git add it, and ${again}."$'\n'
    else foot+="  1. Fix what the output above names (a tool, a service, the environment), then ${again}."$'\n'; fi
    foot+="  2. qg explain <id> says what a gate checks and why; qg last prints this refusal again."$'\n'
    # Each route named here passes the refusal it is printed for: no override reaches the push rows
    # or a looser baseline, and only qg baseline at a terminal accepts a new floor.
    local n=3 others=0
    for id in "${ids[@]}"; do [ "$id" = baseline-loosened ] || others=1; done
    if qg_agent; then
        foot+='  3. Agents may not override a gate. If you cannot fix it, stop and tell the operator.'$'\n'
    else
        if [[ " ${ids[*]} " == *' baseline-loosened '* ]]; then
            foot+="  ${n}. Only a human at a terminal, when the looser values are the new floor:"$'\n''     qg baseline --reason "<why>", git add quality/baseline.tsv, commit, then push. It records that exact file as the new floor; a hand edit stays refused.'$'\n'
            n=$((n + 1))
        fi
        if [ "$others" -eq 0 ]; then :
        elif [ "$event" = push ]; then
            foot+="  ${n}. A worse push row is fixed in code; no override passes it."$'\n'
        elif [ "$ref" != '-' ] && [ "$ref" != ':index' ]; then
            foot+="  ${n}. Only a human at a terminal, when this commit must be pushed as it is:"$'\n''     qg override --reason "<why>" --push <sha>   then push again. The push rows still run.'$'\n'
        else
            foot+="  ${n}. Only a human at a terminal, when the gate itself is wrong:"$'\n''     git add what you commit, then qg override --reason "<why>", then git commit with no path (once, for exactly this staged content).'$'\n'
        fi
    fi
    foot+="(qg is ${qg})"$'\n'

    mkdir -p "$last" 2>/dev/null && printf '%s%s' "$out" "$foot" > "${last}/REFUSAL.txt"
    local cut=$'\n''... cut here; run `qg last` for the whole refusal.'$'\n' room
    # Two characters for the blank lines printed around the text.
    room=$((QG_REFUSAL_MAX - ${#foot} - ${#cut} - 2))
    [ $(( ${#out} + ${#foot} + 2 )) -le "$QG_REFUSAL_MAX" ] || out="$(qg_utf8_trim "${out:0:$room}")${cut}"
    printf '\n%s%s\n' "$out" "$foot" >&2
}
