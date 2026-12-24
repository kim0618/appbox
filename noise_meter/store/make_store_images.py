"""스토어 스크린샷(1080x1920)과 그래픽 이미지(1024x500)를 store/raw 화면으로 만든다.
store/raw는 STORE=1 flutter test --update-goldens test/screens_test.dart 로 그린다."""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import os
D = os.path.dirname(os.path.abspath(__file__))
BOLD = os.path.expanduser('~/.local/share/fonts/gfonts/NotoSansKR-Bold.ttf')
REG = os.path.expanduser('~/.local/share/fonts/NotoSansKR-Regular.ttf')
AMBER, WHITE, SUB, BG1, BG2, LINE = (255, 191, 82), (246, 246, 238), (198, 201, 195), (30, 35, 40), (17, 20, 24), (58, 64, 68)

def bg(w, h):
    im = Image.new('RGB', (w, h), BG2)
    d = ImageDraw.Draw(im)
    for y in range(h):
        t = y / h
        d.line([(0, y), (w, y)], fill=tuple(int(BG1[i] * (1 - t) + BG2[i] * t) for i in range(3)))
    glow = Image.new('L', (w, h), 0)
    ImageDraw.Draw(glow).ellipse((w * .1, -h * .25, w * .9, h * .25), fill=60)
    glow = glow.filter(ImageFilter.GaussianBlur(120))
    im.paste(Image.new('RGB', (w, h), (90, 70, 30)), (0, 0), glow)
    return im

def caption(d, w, y, line1, line2, hl):
    f1 = ImageFont.truetype(BOLD, 78)
    f2 = ImageFont.truetype(REG, 44)
    # line1 안에서 hl 단어만 앰버
    x = (w - d.textlength(line1, font=f1)) / 2
    if hl and hl in line1:
        a, b = line1.split(hl, 1)
        for part, col in [(a, WHITE), (hl, AMBER), (b, WHITE)]:
            d.text((x, y), part, font=f1, fill=col); x += d.textlength(part, font=f1)
    else:
        d.text((x, y), line1, font=f1, fill=WHITE)
    d.text(((w - d.textlength(line2, font=f2)) / 2, y + 110), line2, font=f2, fill=SUB)

def screen(name, cut):
    s = Image.open(f'{D}/raw/{name}.png').convert('RGB')
    return s.crop((0, 0, s.width, cut))

def shot(out, name, cut, line1, line2, hl):
    W, H = 1080, 1920
    im = bg(W, H); d = ImageDraw.Draw(im)
    caption(d, W, 110, line1, line2, hl)
    s = screen(name, cut)
    y = 330
    sw = min(920, int((H - 40 - y) * s.width / s.height)); sh = int(s.height * sw / s.width)
    s = s.resize((sw, sh), Image.LANCZOS)
    x = (W - sw) // 2
    shadow = Image.new('L', (W, H), 0)
    ImageDraw.Draw(shadow).rounded_rectangle((x, y + 20, x + sw, y + sh + 20), 56, fill=160)
    im.paste((0, 0, 0), (0, 0), shadow.filter(ImageFilter.GaussianBlur(30)))
    m = Image.new('L', (sw, sh), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, sw - 1, sh - 1), 52, fill=255)
    im.paste(s, (x, y), m)
    ImageDraw.Draw(im).rounded_rectangle((x - 2, y - 2, x + sw + 1, y + sh + 1), 54, outline=LINE, width=4)
    im.save(f'{D}/play/{out}.png', optimize=True)

shot('1', '01_measure', 1750, '지금 소음, 몇 dB일까?', '마이크로 바로 재고 어느 정도 소리인지 알려 줘요', 'dB')
shot('2', '02_recording', 1920, '밤새 켜 두면 층간소음 기록', '화면을 꺼도 계속 기록해요', '층간소음')
shot('3', '04_detail', 1750, '큰 소리 난 시각과 횟수', '언제 얼마나 컸는지 한눈에, 이미지로 저장·공유', '시각과 횟수')
shot('4', '03_list', 1750, '날짜별 기록과 메모', '"윗집 쿵쿵"처럼 상황까지 남겨 두세요', '날짜별')
shot('5', '05_settings', 1800, '내 휴대폰에 맞게 보정', '큰 소리 기준도 직접 정해요', '보정')

# 그래픽 이미지 1024x500
W, H = 1024, 500
im = bg(W, H); d = ImageDraw.Draw(im)
icon = Image.open(f'{D}/../assets/icon/icon.png').convert('RGB').resize((150, 150), Image.LANCZOS)
m = Image.new('L', (150, 150), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, 149, 149), 34, fill=255)
im.paste(icon, (70, 120), m)
d.text((70, 300), '소음 측정기', font=ImageFont.truetype(BOLD, 64), fill=WHITE)
d.text((72, 388), '층간소음 기록', font=ImageFont.truetype(BOLD, 40), fill=AMBER)
g = Image.open(f'{D}/raw/01_measure.png').convert('RGB')
g = g.crop((40, 150, 1040, 680))  # 계기판 카드 위쪽
gw = 470; gh = int(g.height * gw / g.width); g = g.resize((gw, gh), Image.LANCZOS)
gm = Image.new('L', (gw, gh), 0); ImageDraw.Draw(gm).rounded_rectangle((0, 0, gw - 1, gh - 1), 32, fill=255)
im.paste(g, (W - gw - 60, (H - gh) // 2), gm)
im.save(f'{D}/play/feature_1024x500.png', optimize=True)
print('ok')
