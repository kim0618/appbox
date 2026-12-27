"""스토어 스크린샷(1080x1920)과 그래픽 이미지(1024x500)를 store/raw 화면으로 만든다.
store/raw는 test/goldens(flutter test --update-goldens test/screens_test.dart, 824x1830)에서 복사한다.
그래픽 이미지는 앱 아이콘(assets/icon/icon.png)이 있어야 만든다."""
from PIL import Image, ImageDraw, ImageFont
import os
D = os.path.dirname(os.path.abspath(__file__))
BOLD = os.path.expanduser('~/.local/share/fonts/gfonts/NotoSansKR-Bold.ttf')
REG = os.path.expanduser('~/.local/share/fonts/NotoSansKR-Regular.ttf')
VIOLET, WHITE, SUB, BG1, BG2, LINE = (150, 136, 255), (244, 244, 246), (178, 180, 190), (36, 33, 58), (14, 14, 18), (58, 56, 80)

def bg(w, h):
    im = Image.new('RGB', (w, h), BG2)
    d = ImageDraw.Draw(im)
    for y in range(h):
        t = min(1, y / (h * 0.75))
        d.line([(0, y), (w, y)], fill=tuple(int(BG1[i] * (1 - t) + BG2[i] * t) for i in range(3)))
    return im

def caption(d, w, y, line1, line2, hl):
    f1 = ImageFont.truetype(BOLD, 76)
    f2 = ImageFont.truetype(REG, 42)
    x = (w - d.textlength(line1, font=f1)) / 2
    a, b = line1.split(hl, 1) if hl in line1 else (line1, '')
    for part, col in [(a, WHITE), (hl if hl in line1 else '', VIOLET), (b, WHITE)]:
        d.text((x, y), part, font=f1, fill=col); x += d.textlength(part, font=f1)
    d.text(((w - d.textlength(line2, font=f2)) / 2, y + 110), line2, font=f2, fill=SUB)

def shot(out, name, line1, line2, hl, top=0, cut=1830):
    W, H = 1080, 1920
    im = bg(W, H); d = ImageDraw.Draw(im)
    caption(d, W, 110, line1, line2, hl)
    s = Image.open(f'{D}/raw/{name}.png').convert('RGB').crop((0, top, 824, cut))
    y = 330
    sw = min(880, int((H - 40 - y) * s.width / s.height)); sh = int(s.height * sw / s.width)
    s = s.resize((sw, sh), Image.LANCZOS)
    x = (W - sw) // 2
    m = Image.new('L', (sw, sh), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, sw - 1, sh - 1), 52, fill=255)
    im.paste(s, (x, y), m)
    ImageDraw.Draw(im).rounded_rectangle((x - 2, y - 2, x + sw + 1, y + sh + 1), 54, outline=LINE, width=4)
    im.save(f'{D}/play/{out}.png', optimize=True)

shot('1', '02_editor_faces', '얼굴은 자동으로 찾아요', '얼굴마다 눌러서 가리기를 켜고 꺼요', '자동으로')
shot('2', '03_editor_brush', '나머지는 손가락으로', '번호판·이름표·송장도 칠해서 가려요', '손가락으로')
shot('3', '05_home_recent', '모자이크·블러·가리기', '세기 5단계, 원하는 방법으로 가려요', '블러', cut=1450)
shot('4', '04_done', '위치정보는 지우고 저장', '원본 화질 그대로, 찍은 장소는 안 남겨요', '위치정보')
shot('5', '06_settings', '사진은 폰 밖으로 안 나가요', '얼굴 찾기도 가리기도 이 폰 안에서', '폰 밖으로', cut=1400)

icon_path = f'{D}/../assets/icon/icon.png'
if os.path.exists(icon_path):
    W, H = 1024, 500
    im = bg(W, H); d = ImageDraw.Draw(im)
    icon = Image.open(icon_path).convert('RGB').resize((150, 150), Image.LANCZOS)
    m = Image.new('L', (150, 150), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, 149, 149), 34, fill=255)
    im.paste(icon, (70, 100), m)
    d.text((70, 280), '모자이크', font=ImageFont.truetype(BOLD, 60), fill=WHITE)
    d.text((72, 370), '얼굴 자동 모자이크·블러', font=ImageFont.truetype(BOLD, 36), fill=VIOLET)
    # 오른쪽: 홈 예시와 같은 사진의 원본 → 가린 결과
    g = Image.new('RGB', (520, 250), BG2)
    for i, n in enumerate(['hero_before', 'hero_after']):
        g.paste(Image.open(f'{D}/../assets/{n}.jpg').convert('RGB').resize((240, 240), Image.LANCZOS), (i * 280, 5))
    ImageDraw.Draw(g).text((247, 100), '→', font=ImageFont.truetype(BOLD, 40), fill=VIOLET)
    gw, gh = g.size
    g = g.resize((gw, gh), Image.LANCZOS)
    gm = Image.new('L', (gw, gh), 0); ImageDraw.Draw(gm).rectangle((0, 0, gw - 1, gh - 1), fill=255)
    im.paste(g, (W - gw - 40, (H - gh) // 2), gm)
    im.save(f'{D}/play/feature_1024x500.png', optimize=True)
else:
    print('아이콘이 없어 그래픽 이미지는 건너뜀')
print('ok')
