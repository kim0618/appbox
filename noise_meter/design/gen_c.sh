#!/bin/bash
C=$(ls -d ~/.vscode-server/extensions/openai.chatgpt-*-linux-x64 | sort | tail -1)/bin/linux-x86_64/codex
cd ~/appbox/noise_meter/design
timeout 1800 $C exec --skip-git-repo-check -s workspace-write --image=main_B.png --image=proto/main_dark.png -- 'You are a top mobile UI designer. Read brief_c.md and follow it. Image 1 = main_B.png (user liked: crisp, bold, readable). Image 2 = proto/main_dark.png (user rejected: bland). Make bold, polished designs. Final summary in Korean, 3 lines.' < /dev/null > proto_c/log.txt 2>&1
cd proto_c && for v in v1 v2; do node ~/appbox/tools/shot.cjs $v.html $v.png; done
python3 -c "
from PIL import Image
ims=[Image.open(f).convert('RGB') for f in ['../main_B.png','v1.png','v2.png']];h=1400
ims=[i.resize((int(i.width*h/i.height),h)) for i in ims];o=Image.new('RGB',(sum(i.width for i in ims)+80,h),'white');x=0
for i in ims:o.paste(i,(x,0));x+=i.width+40
o.save('cmp.png')"
