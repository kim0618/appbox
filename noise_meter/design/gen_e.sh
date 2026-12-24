#!/bin/bash
C=$(ls -d ~/.vscode-server/extensions/openai.chatgpt-*-linux-x64 | sort | tail -1)/bin/linux-x86_64/codex
cd ~/appbox/noise_meter/design
timeout 2400 $C exec --skip-git-repo-check -s workspace-write --image=proto_d/g2.png -- 'You are a top mobile UI designer. Read brief_e.md and follow it exactly. The attached image is the approved design (screens/01_measure.html). Reuse its CSS. Final summary in Korean, 4 lines.' < /dev/null > screens/log.txt 2>&1
cd screens && for f in 01_measure 02_recording 03_list 04_detail 05_settings; do node ~/appbox/tools/shot.cjs $f.html $f.png; done
python3 -c "
from PIL import Image
fs=['01_measure','02_recording','03_list','04_detail','05_settings']
ims=[Image.open(f+'.png').convert('RGB') for f in fs];h=1400
ims=[i.resize((int(i.width*h/i.height),h)) for i in ims];o=Image.new('RGB',(sum(i.width for i in ims)+40*4,h),'white');x=0
for i in ims:o.paste(i,(x,0));x+=i.width+40
o.save('all.png')"
