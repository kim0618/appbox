#!/bin/bash
# 수평계 측정 화면 방향 시안 3개(이미지). 소음 측정기 gen_main.sh와 같은 방식.
C=$(ls -d ~/.vscode-server/extensions/openai.chatgpt-*-linux-x64 | sort | tail -1)/bin/linux-x86_64/codex
cd ~/appbox/level/design
REFS="--image=ref/r2_0.png --image=ref/r3_0.png --image=ref/r4_0.png --image=ref/r1_0.png"
COMMON='Realistic high-fidelity mobile app UI screenshot mockup, single Android phone screen only, portrait 9:19.5, flat screen image with no phone frame, no hands, no background scene. App: a Korean spirit level / inclinometer app for hanging frames, leveling shelves, desks and washing machines. The attached images are competitor apps to AVOID resembling (no lime-yellow glass vials filling the screen, no red balls, no saturated yellow or blue full-screen backgrounds). Screen content, all labels in Korean: top bar with app title "수평계" and two small icons (records, settings); a two-option switch "바닥 수평" (selected, small badge "자동") and "모서리 각도"; the main element is a large circular bubble level with concentric rings and a crosshair, the bubble slightly off-center toward upper right; two large readings "가로 0.8°" and "세로 0.3°"; a status line "오른쪽이 조금 높아요"; three buttons "보정", "고정", "기록"; a slim 320x50 banner ad placeholder at the bottom labeled "광고". Design rules: looks like a real shipped premium utility made by a careful designer, the measured numbers are the hero, strong typographic hierarchy, crisp and confident (not bland, not empty-gray), no glassmorphism, no emoji, no illustrations, no decorative gradients. Korean text must be crisp and correctly spelled.'
gen() { [ -f "$1" ] || timeout 900 $C exec --skip-git-repo-check -s workspace-write $REFS -- "\$imagegen $COMMON Style direction: $2 Save the generated image exactly as produced as $1 in the current directory." < /dev/null > "log_$1.txt" 2>&1; ls -la "$1"; }
gen main_A.png 'A: precision instrument on paper. Warm off-white paper background, white cards, deep ink-black text, one deep green accent for the level state and primary button, engraved-looking fine tick marks and degree scales like a machinist tool, very large tabular numerals.'
gen main_B.png 'B: dark graphite workshop tool. Charcoal/graphite background, off-white huge numerals, the bubble rendered as a small restrained glass dot with a subtle emerald tint, thin bright tick rings, accent emerald green only for "level" state, orange for tilted, like a premium digital inclinometer.'
gen main_C.png 'C: bold horizon. Light theme where a tilting horizon line divides the circle (sky white / ground soft green) showing the tilt direction at a glance, giant bold degree number, rounded cards, friendly home-DIY feel for apartment residents, still clean and modern, accent forest green.'
python3 -c "
from PIL import Image
import os
fs=[f for f in ['main_A.png','main_B.png','main_C.png'] if os.path.exists(f)]
ims=[Image.open(f).convert('RGB') for f in fs];h=1400
ims=[i.resize((int(i.width*h/i.height),h)) for i in ims];o=Image.new('RGB',(sum(i.width for i in ims)+40*len(ims),h),'white');x=0
for i in ims:o.paste(i,(x,0));x+=i.width+40
o.save('main_compare.png')"
