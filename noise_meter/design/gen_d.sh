#!/bin/bash
C=$(ls -d ~/.vscode-server/extensions/openai.chatgpt-*-linux-x64 | sort | tail -1)/bin/linux-x86_64/codex
cd ~/appbox/noise_meter/design
timeout 1500 $C exec --skip-git-repo-check -s workspace-write --image=proto_c/v1.png -- 'You are a top mobile UI designer. Read brief_d.md and follow it exactly. The attached image is the current design (base.html rendered). Change only the gauge. Final summary in Korean, 3 lines.' < /dev/null > proto_d/log.txt 2>&1
cd proto_d && for v in g1 g2; do node ~/appbox/tools/shot.cjs $v.html $v.png; done
python3 -c "
from PIL import Image
ims=[Image.open(f).convert('RGB') for f in ['../proto_c/v1.png','g1.png','g2.png']];h=1400
ims=[i.resize((int(i.width*h/i.height),h)) for i in ims];o=Image.new('RGB',(sum(i.width for i in ims)+80,h),'white');x=0
for i in ims:o.paste(i,(x,0));x+=i.width+40
o.save('cmp.png')"
