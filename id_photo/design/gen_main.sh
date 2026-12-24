#!/bin/bash
C=$(ls -d ~/.vscode-server/extensions/openai.chatgpt-*-linux-x64 | sort | tail -1)/bin/linux-x86_64/codex
cd ~/appbox/id_photo/design
timeout 2700 $C exec --skip-git-repo-check -s workspace-write --image=ref/r2_1.png --image=ref/r3_2.png --image=ref/r6_2.png -- 'You are a top mobile UI designer. Read brief_main.md and follow it exactly. The attached images are competitor apps to AVOID resembling. Make bold, crisp, polished screens. Final summary in Korean, 5 lines.' < /dev/null > screens/log.txt 2>&1
cd screens && for f in 01_home 02_camera 03_check 04_save 05_guide; do [ -f $f.html ] && node ~/appbox/tools/shot.cjs $f.html $f.png; done
python3 -c "
from PIL import Image
import os
fs=[f for f in ['01_home','02_camera','03_check','04_save','05_guide'] if os.path.exists(f+'.png')]
ims=[Image.open(f+'.png').convert('RGB') for f in fs];h=1400
ims=[i.resize((int(i.width*h/i.height),h)) for i in ims];o=Image.new('RGB',(sum(i.width for i in ims)+40*len(ims),h),'white');x=0
for i in ims:o.paste(i,(x,0));x+=i.width+40
o.save('00_all.png')"
