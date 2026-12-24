"""스토어 스크린샷(1080x1920)과 그래픽 이미지(1024x500)를 store/raw 화면으로 만든다.
store/raw는 test/goldens(flutter test --update-goldens test/screens_test.dart, 824x1830)에서 복사한다."""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import os
D = os.path.dirname(os.path.abspath(__file__))
BOLD = os.path.expanduser('~/.local/share/fonts/gfonts/NotoSansKR-Bold.ttf')
REG = os.path.expanduser('~/.local/share/fonts/NotoSansKR-Regular.ttf')
BLUE, INK, SUB, BG1, BG2, LINE = (36, 83, 214), (22, 32, 44), (106, 115, 126), (235, 240, 253), (244, 245, 247), (214, 220, 230)

def bg(w, h):
    im = Image.new('RGB', (w, h), BG2)
    d = ImageDraw.Draw(im)
    for y in range(h):
        t = min(1, y / (h * .6))
        d.line([(0, y), (w, y)], fill=tuple(int(BG1[i] * (1 - t) + BG2[i] * t) for i in range(3)))
    return im

def caption(d, w, y, line1, line2, hl):
    f1 = ImageFont.truetype(BOLD, 76)
    f2 = ImageFont.truetype(REG, 42)
    x = (w - d.textlength(line1, font=f1)) / 2
    if hl and hl in line1:
        a, b = line1.split(hl, 1)
        for part, col in [(a, INK), (hl, BLUE), (b, INK)]:
            d.text((x, y), part, font=f1, fill=col); x += d.textlength(part, font=f1)
    else:
        d.text((x, y), line1, font=f1, fill=INK)
    d.text(((w - d.textlength(line2, font=f2)) / 2, y + 110), line2, font=f2, fill=SUB)

def shot(out, name, cut, line1, line2, hl):
    W, H = 1080, 1920
    im = bg(W, H); d = ImageDraw.Draw(im)
    caption(d, W, 110, line1, line2, hl)
    s = Image.open(f'{D}/raw/{name}.png').convert('RGB')
    s = s.crop((0, 0, s.width, cut))
    y = 330
    sw = min(880, int((H - 40 - y) * s.width / s.height)); sh = int(s.height * sw / s.width)
    s = s.resize((sw, sh), Image.LANCZOS)
    x = (W - sw) // 2
    shadow = Image.new('L', (W, H), 0)
    ImageDraw.Draw(shadow).rounded_rectangle((x, y + 16, x + sw, y + sh + 16), 56, fill=70)
    im.paste((60, 70, 90), (0, 0), shadow.filter(ImageFilter.GaussianBlur(30)))
    m = Image.new('L', (sw, sh), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, sw - 1, sh - 1), 52, fill=255)
    im.paste(s, (x, y), m)
    ImageDraw.Draw(im).rounded_rectangle((x - 2, y - 2, x + sw + 1, y + sh + 1), 54, outline=LINE, width=4)
    im.save(f'{D}/play/{out}.png', optimize=True)

shot('1', '02_camera', 1830, '찍는 동안 규격을 바로 안내', '정면·기울기·밝기·배경·거리를 실시간으로 확인해요', '바로 안내')
shot('2', '03_check', 1700, '머리 길이·배경 자동 점검', '9가지 항목을 점검하고 이유까지 알려 줘요', '자동 점검')
shot('3', '04_save', 1700, '온라인 제출 파일과 인화용', '정부24 제출 크기 JPG, 4×6 인화지 배치까지', '인화용')
shot('4', '01_home', 1600, '여권·주민등록증·운전면허', '이력서·반명함까지 규격 4가지', '여권')
shot('5', '05_guide', 1700, '규격을 쉽게 정리', '꼭 지킬 것과 안 되는 사진을 한눈에', '쉽게')

W, H = 1024, 500
im = bg(W, H); d = ImageDraw.Draw(im)
icon = Image.open(f'{D}/../assets/icon/icon.png').convert('RGB').resize((150, 150), Image.LANCZOS)
m = Image.new('L', (150, 150), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, 149, 149), 34, fill=255)
im.paste(icon, (70, 110), m)
d.text((70, 290), '증명사진', font=ImageFont.truetype(BOLD, 64), fill=INK)
d.text((72, 380), '여권·주민등록증 규격 촬영', font=ImageFont.truetype(BOLD, 36), fill=BLUE)
g = Image.open(f'{D}/raw/03_check.png').convert('RGB').crop((20, 110, 804, 760))
gw = 440; gh = int(g.height * gw / g.width); g = g.resize((gw, gh), Image.LANCZOS)
gm = Image.new('L', (gw, gh), 0); ImageDraw.Draw(gm).rounded_rectangle((0, 0, gw - 1, gh - 1), 28, fill=255)
im.paste(g, (W - gw - 50, (H - gh) // 2), gm)
ImageDraw.Draw(im).rounded_rectangle((W - gw - 52, (H - gh) // 2 - 2, W - 49, (H - gh) // 2 + gh + 1), 30, outline=LINE, width=3)
im.save(f'{D}/play/feature_1024x500.png', optimize=True)
print('ok')
