#!/usr/bin/env bash
# dispatch.sh — run the sloppetition model comparison described in README.md
#
# Each ollama model runs every prompt in prompts/ (sorted order) in a single
# session via the pi harness: the first prompt creates the session, the rest
# resume it, so the model can plan then implement based on that plan.
# monado/ is reset to the pinned (upstream) commit before each model run and
# again afterwards; the diff produced by the whole run is captured to
# results/<model>.diff.
#
# Default mode is DRY RUN (prints the exact commands, runs nothing).
# Pass --run to execute.
#
# Usage:
#   ./dispatch.sh            # dry run: print commands, no execution
#   ./dispatch.sh --run      # actually run all models
#   ./dispatch.sh --run --models lfm3:1.7b,ornith-1.5:9b   # subset
#   ./dispatch.sh --run --out results/
set -euo pipefail

MODELS=("gpt-oss:20b" "granite4.2:8b" "qwen3.5:9b" "gemma4:12b" "ornith-1.5:9b" "lfm3:1.7b")
PROVIDER="ollama"
TOOLS="read,grep,find,ls,write,edit,codemode,web_search,fetch"
OUT_DIR="results"
RUN=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --run) RUN=1; shift ;;
    --models) IFS=',' read -ra MODELS <<< "$2"; shift 2 ;;
    --out) OUT_DIR="$2"; shift 2 ;;
    --provider) PROVIDER="$2"; shift 2 ;;
    -h|--help) grep '^#' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
OUT_DIR="$(readlink -m "$OUT_DIR")"

PROMPTS=()
mapfile -t PROMPTS < <(ls prompts/*.md 2>/dev/null | sort)

# ---------------------------------------------------------------------------
# helpers
# ---------------------------------------------------------------------------

session_id_for() { echo "sloppetition-$1"; }
safe_name()      { echo "${1//:/_}"; }

reset_monado() {
  git -C monado reset --hard "$UPSTREAM_HEAD" > /dev/null
  git -C monado clean -fd > /dev/null
}

delete_stale_session() {
  find "$HOME/.pi/agent/sessions" -name "*_$1.jsonl" -print -delete 2>/dev/null
}

pull_model() {
  if ! ollama list 2>/dev/null | awk '{print $1}' | grep -qx "$1"; then
    echo "  (pulling $1)"
    ollama pull "$1"
  fi
}

export_session() {
  local session_id="$1" html="$2" export_log="$3"
  local session_file
  session_file="$(find "$HOME/.pi/agent/sessions" -name "*_${session_id}.jsonl" -print -quit 2>/dev/null)"
  if [[ -n "$session_file" ]]; then
    pi --export "$session_file" "$html" > "$export_log" 2>&1 || true
  else
    echo "  WARNING: session file for '${session_id}' not found; skipping HTML export"
  fi
}

# ---------------------------------------------------------------------------
# pre-flight
# ---------------------------------------------------------------------------

echo "=== sloppetition dispatch ==="
echo "models:   ${MODELS[*]}"
echo "provider: ${PROVIDER}"
echo "tools:    ${TOOLS}"
echo "prompts:  ${PROMPTS[*]}"
echo "output:   ${OUT_DIR}/"
echo ""

FATAL=0

if [[ ${#PROMPTS[@]} -eq 0 ]]; then
  echo "WARNING: no prompts found in prompts/"
  [[ "$RUN" -eq 1 ]] && FATAL=1
fi
if [[ ! -e monado/src ]]; then
  echo "WARNING: monado submodule not initialized (run: git submodule update --init)."
  [[ "$RUN" -eq 1 ]] && FATAL=1
fi
if ! command -v pi >/dev/null; then
  echo "ERROR: pi not found in PATH." >&2
  exit 1
fi
if [[ ! -f "$HOME/.pi/agent/models.json" ]] || ! grep -q '"ollama"' "$HOME/.pi/agent/models.json"; then
  echo "WARNING: ollama provider not configured in ~/.pi/agent/models.json (see README.md)."
  [[ "$RUN" -eq 1 ]] && FATAL=1
fi
if command -v ollama >/dev/null; then
  if ! ollama list 2>/dev/null | grep -q .; then
    echo "NOTE: ollama has no models pulled yet — models will be pulled as they are tested."
  else
    for m in "${MODELS[@]}"; do
      ollama list 2>/dev/null | awk '{print $1}' | grep -qx "$m" || \
        echo "WARNING: '$m' not in local ollama list."
    done
  fi
else
  echo "WARNING: ollama not found in PATH."
fi

UPSTREAM_HEAD=""
if [[ -e monado/src ]]; then
  UPSTREAM_HEAD="$(git -C monado rev-parse HEAD 2>/dev/null || true)"
  echo "upstream:  monado @ ${UPSTREAM_HEAD:-unknown}"
  if [[ -n "$(git -C monado status --porcelain 2>/dev/null)" ]]; then
    echo "NOTE: monado/ has uncommitted changes; they will be reset (and captured) to the pinned commit."
  fi
  echo ""
fi

if [[ "$FATAL" -eq 1 ]]; then
  echo "ERROR: aborting." >&2
  exit 1
fi

# ---------------------------------------------------------------------------
# per-model dispatch
# ---------------------------------------------------------------------------

run_model() {
  local m="$1"
  local safe session_id log html export_log diff_file
  safe="$(safe_name "$m")"
  session_id="$(session_id_for "$safe")"
  log="${OUT_DIR}/${safe}.log"
  html="${OUT_DIR}/${safe}.html"
  export_log="${OUT_DIR}/${safe}.export.log"
  diff_file="${OUT_DIR}/${safe}.diff"

  local first=1 p
  for p in "${PROMPTS[@]}"; do
    if [[ "$first" -eq 1 ]]; then
      echo "cd monado && pi --provider ${PROVIDER} --model ${m} --session-id ${session_id} -p --tools ${TOOLS} @../${p}"
      first=0
    else
      echo "cd monado && pi --session ${session_id} -p --tools ${TOOLS} @../${p}"
    fi
  done
  echo "  (log: ${log}; diff: ${diff_file}; html: ${html})"
  echo ""

  [[ "$RUN" -eq 0 ]] && return

  local start rc_plan=0 rc_impl=0
  start=$(date +%s)

  pull_model "$m"

  # Clean monado/ before the run
  reset_monado

  # Fresh session for a rerun (delete any stale transcript with this id)
  delete_stale_session "$session_id"

  first=1
  for p in "${PROMPTS[@]}"; do
    if [[ "$first" -eq 1 ]]; then
      (cd monado && pi --provider "${PROVIDER}" --model "${m}" --session-id "${session_id}" \
        -p --tools "${TOOLS}" @../"${p}" > "${log}" 2>&1) || rc_plan=$?
      first=0
    else
      (cd monado && pi --provider "${PROVIDER}" --model "${m}" --session "${session_id}" \
        -p --tools "${TOOLS}" @../"${p}" >> "${log}" 2>&1) || rc_impl=$?
    fi
  done
  local end
  end=$(date +%s)

  # Capture everything the run changed, then restore the pinned state
  git -C monado add -A
  git -C monado diff --cached > "${diff_file}"
  reset_monado

  export_session "$session_id" "$html" "$export_log"

  printf '    exit=%d/%d (plan/impl)  elapsed=%ds  diff=%s\n\n' \
    "$rc_plan" "$rc_impl" "$((end-start))" "${diff_file}"
}

[[ "$RUN" -eq 1 ]] && mkdir -p "${OUT_DIR}"

for m in "${MODELS[@]}"; do
  echo "--- ${m} ---"
  run_model "$m"
done

if [[ "$RUN" -eq 0 ]]; then
  echo "DRY RUN — nothing executed. Re-run with --run to dispatch."
  exit 0
fi
