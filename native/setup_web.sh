#!/usr/bin/env bash
# Creates the web project and adds this app's settings and voice support to it.
set -euo pipefail
[ -d web ] || flutter create --platforms=web --project-name dashavataram_planner .
cp native/voice.js web/voice.js
if ! grep -q 'voice.js' web/index.html; then
  sed -i 's#<script src="flutter_bootstrap.js"#<script src="voice.js"></script>\n  &#' web/index.html
  sed -i 's#<title>[^<]*</title>#<title>Dashavataram 2027</title>#' web/index.html
  sed -i 's#"dashavataram_planner"#"Dashavataram 2027"#g; s#A new Flutter project.#Interactive Dashavataram 2027 planner#' web/manifest.json web/index.html
fi
grep -q 'voice.js' web/index.html || { echo 'Could not add voice.js to web/index.html'; exit 1; }
