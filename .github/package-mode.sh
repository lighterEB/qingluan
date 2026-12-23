#!/bin/bash
# 只有公开 main 的版本变更和获准的候选补建可以归档。PR 永远只做打包演练。
set -euo pipefail
mode=none
if [[ $GITHUB_EVENT_NAME == pull_request && $HEAD_REPO == "$GITHUB_REPOSITORY" && $GITHUB_HEAD_REF == release/* ]]; then
  mode=rehearse
elif [[ $GITHUB_REF == refs/heads/main && $PRIVATE_REPOSITORY == false ]]; then
  if [[ $GITHUB_EVENT_NAME == workflow_dispatch && $CANDIDATE == true ]]; then
    mode=archive
  elif [[ $GITHUB_EVENT_NAME == push ]]; then
    previous=$(git show "$BEFORE_SHA:VERSION")
    if [[ $previous != "$(<VERSION)" ]]; then mode=archive; fi
  fi
fi
printf 'package_mode=%s\n' "$mode"
