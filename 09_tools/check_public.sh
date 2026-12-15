#!/usr/bin/env bash
# check_public.sh -- run from anywhere inside this repo before committing.
#
# This repo is visible to students. The script lists every tracked or staged
# file whose path contains a word that suggests instructor-only material
# (solution, answer, key, rubric, quiz, exam, instructor) and exits with an
# error if it finds any. Words are matched only as whole path pieces, so
# names like "examples" or "keyboard" are not flagged.

cd "$(git rev-parse --show-toplevel)" || exit 2

pattern='(^|[/_ .#-])(solutions?|answers?|keys?|rubrics?|quiz(zes)?|exams?|instructor)([/_ .#-]|$)'

# Tracked files plus anything staged for the next commit.
hits=$( { git ls-files; git diff --cached --name-only; } | sort -u | grep -Ei "$pattern" || true)

if [ -n "$hits" ]; then
  echo "These files look like instructor-only material and should not be in the public repo:"
  echo "$hits"
  exit 1
fi
echo "check_public: no instructor-only-looking file names found."
