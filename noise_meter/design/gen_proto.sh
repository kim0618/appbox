#!/bin/bash
C=$(ls -d ~/.vscode-server/extensions/openai.chatgpt-*-linux-x64 | sort | tail -1)/bin/linux-x86_64/codex
cd ~/appbox/noise_meter/design
timeout 1800 $C exec --skip-git-repo-check -s workspace-write --image=ref/r0_0.png --image=ref/r2_0.png --image=ref/r3_0.png --image=ref/r4_0.png -- 'You are a senior product designer who also writes clean front-end code. Read brief_main.md in the current directory and follow it exactly. The attached images are competitor screenshots (also in ref/). Produce the deliverables in proto/. Render with the node command in the brief, open the PNGs to review them yourself, and iterate at least twice before finishing. Final summary in Korean.' < /dev/null > proto/log.txt 2>&1
ls -la proto
