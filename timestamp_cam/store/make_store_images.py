"""스토어 스크린샷(1080x1920)과 그래픽 이미지(1024x500)를 store/raw 화면으로 만든다.
store/raw는 test/goldens(flutter test --update-goldens test/screens_test.dart, 824x1830)에서 복사한다."""
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import os
D = os.path.dirname(os.path.abspath(__file__))
BOLD = os.path.expanduser('~/.local/share/fonts/gfonts/NotoSansKR-Bold.ttf')
REG = os.path.expanduser('~/.local/share/fonts/NotoSansKR-Regular.ttf')
ORANGE, WHITE, SUB, BG1, BG2, LINE = (242, 106, 46), (246, 246, 244), (190, 192, 196), (34, 36, 40), (16, 17, 19), (60, 62, 66)

def bg(w, h):
    im = Image.new('RGB', (w, h), BG2)
    d = ImageDraw.Draw(im)
    for y in range(h):
        t = y / h
        d.line([(0, y), (w, y)], fill=tuple(int(BG1[i] * (1 - t) + BG2[i] * t) for i in range(3)))
    return im

def caption(d, w, y, line1, line2, hl):
    f1 = ImageFont.truetype(BOLD, 76)
    f2 = ImageFont.truetype(REG, 42)
    x = (w - d.textlength(line1, font=f1)) / 2
    if hl and hl in line1:
        a, b = line1.split(hl, 1)
        for part, col in [(a, WHITE), (hl, ORANGE), (b, WHITE)]:
            d.text((x, y), part, font=f1, fill=col); x += d.textlength(part, font=f1)
    else:
        d.text((x, y), line1, font=f1, fill=WHITE)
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
    m = Image.new('L', (sw, sh), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, sw - 1, sh - 1), 52, fill=255)
    im.paste(s, (x, y), m)
    ImageDraw.Draw(im).rounded_rectangle((x - 2, y - 2, x + sw + 1, y + sh + 1), 54, outline=LINE, width=4)
    im.save(f'{D}/play/{out}.png', optimize=True)

shot('1', '01_camera', 1830, '찍는 순간 날짜·시간·주소', '시각과 위치, 메모를 사진에 바로 새겨요', '날짜·시간·주소')
shot('2', '01_camera_table', 1830, '현장 보고는 기록표로', '일시·위치·메모를 표로 정리해요', '기록표')
shot('3', '01_camera_band', 1830, '한 줄 띠로 깔끔하게', '모양 3가지 중 골라 쓰세요', '띠')
shot('4', '02_stamp', 1830, '보일 항목을 내 마음대로', '요일·초·오전오후·주소·좌표·메모를 켜고 꺼요', '내 마음대로')
shot('5', '05_import', 1700, '이미 찍은 사진에도 스탬프', '사진첩 사진을 불러와 찍은 시각으로 넣어요', '이미 찍은 사진')

W, H = 1024, 500
im = bg(W, H); d = ImageDraw.Draw(im)
icon = Image.open(f'{D}/../assets/icon/icon.png').convert('RGB').resize((150, 150), Image.LANCZOS)
m = Image.new('L', (150, 150), 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, 149, 149), 34, fill=255)
im.paste(icon, (70, 110), m)
d.text((70, 290), '타임스탬프 카메라', font=ImageFont.truetype(BOLD, 56), fill=WHITE)
d.text((72, 375), '날짜·시간·위치를 사진에', font=ImageFont.truetype(BOLD, 36), fill=ORANGE)
g = Image.open(f'{D}/raw/01_camera.png').convert('RGB').crop((0, 60, 824, 1080))
gw = 380; gh = int(g.height * gw / g.width)
g = g.resize((gw, gh), Image.LANCZOS)
if gh > H - 60:
    g = g.crop((0, gh - (H - 60), gw, gh)); gh = H - 60
gm = Image.new('L', (gw, gh), 0); ImageDraw.Draw(gm).rounded_rectangle((0, 0, gw - 1, gh - 1), 28, fill=255)
im.paste(g, (W - gw - 50, (H - gh) // 2), gm)
im.save(f'{D}/play/feature_1024x500.png', optimize=True)
print('ok')
