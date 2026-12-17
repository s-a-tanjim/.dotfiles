#!/usr/bin/env bash
# Claude Code status line: model │ branch │ effort │ context bar │ last output │ cost (burn rate)
input=$(cat)
dir=$(jq -r '.workspace.current_dir // .cwd // empty' <<<"$input")
branch=""
if [ -n "$dir" ] && git -C "$dir" rev-parse --git-dir >/dev/null 2>&1; then
  branch=$(git --no-optional-locks -C "$dir" branch --show-current 2>/dev/null)
  # Detached HEAD: show the short commit hash instead
  [ -z "$branch" ] && branch="@$(git --no-optional-locks -C "$dir" rev-parse --short HEAD 2>/dev/null)"
  # Mark uncommitted changes with *
  [ -n "$(git --no-optional-locks -C "$dir" status --porcelain 2>/dev/null | head -1)" ] && branch="$branch*"
fi

jq -r --arg branch "$branch" '
  # Palette: the 16 theme colors of the terminal (bright variants), so the bar follows the terminal theme.
  # Codes: 30-37 normal, 90-97 bright (black red green yellow blue magenta cyan white); "1;" prefix = bold.
  { model: "1;96",         # bold bright cyan
    branch: "95",         # bright magenta
    dim: "90",            # gray: labels, separators, token count, burn rate
    track: "90",          # gray: empty bar cells
    ok: "92",             # context < 50%   (bright green)
    warn: "93",           # context 50-79%  (bright yellow)
    crit: "91",           # context >= 80%  (bright red)
    out: "37",            # plain white
    cost: "93",           # bright yellow
    effort: { low: "37", medium: "37", high: "97",
              xhigh: "1;93", max: "1;91" }
  } as $p
  | def c(code): "\u001b[\(code)m";
    def r: "\u001b[0m";
    def k: if . >= 1000 then "\(. / 1000 | floor)k" else tostring end;
    def rep($s; $n): [range(0; $n)] | map($s) | join("");
    # Two-decimal dollars, e.g. 0.4 -> "$0.40"
    def money: (. * 100 | round) as $c
      | "$\($c / 100 | floor).\($c % 100 | tostring | if length < 2 then "0" + . else . end)";
  (.context_window.used_percentage // 0 | floor) as $pct
  | (if $pct >= 80 then $p.crit elif $pct >= 50 then $p.warn else $p.ok end) as $pc
  | ([[($pct / 10 | round), 10] | min, 0] | max) as $fill
  | (.effort.level // "n/a") as $eff
  | ($p.effort[$eff] // $p.dim) as $ec
  | (.cost.total_cost_usd // 0) as $cost
  | (.cost.total_duration_ms // 0) as $ms
  # Burn rate needs a minute of session time to mean anything
  | (if $ms >= 60000 and $cost > 0 then " \(c($p.dim))(\($cost * 3600000 / $ms | money)/h)\(r)" else "" end) as $burn
  | [ "\(c($p.model))\(.model.display_name // .model.id)\(r)",
      (if $branch != "" then "\(c($p.branch))⎇ \($branch)\(r)" else empty end),
      "\(c($p.dim))effort:\(r) \(c($ec))\($eff)\(r)",
      "\(c($pc))\(rep("▓"; $fill))\(c($p.track))\(rep("░"; 10 - $fill))\(r) \(c($pc))\($pct)%\(r) \(c($p.dim))\(.context_window.total_input_tokens // 0 | k)/\(.context_window.context_window_size // 0 | k)\(r)",
      "\(c($p.dim))out:\(r) \(c($p.out))\(.context_window.total_output_tokens // 0 | k)\(r)",
      "\(c($p.cost))\($cost | money)\(r)\($burn)"
    ] | join(" \(c($p.dim))│\(r) ")' <<<"$input"
