"""완성된 1024 아이콘 그림 하나로 앱 아이콘 파일 세 개를 만든다.
icon.png(옛 안드로이드용 정사각), store_512.png(플레이 스토어), foreground.png(적응형 아이콘 앞면).
적응형 앞면은 108 칸 중 가운데 66 칸 원(안전 영역) 안에 그림 내용이 다 들어오도록 줄이고,
남는 둘레는 원래 그림의 가장자리 색을 늘려 채운다.
사용: python3 make_icon_assets.py <원본.png> <앱/assets/icon 폴더> [축소 비율]
세 번째 값을 주면 자동 계산 대신 그 비율을 쓴다(보이는 원 72칸에 꽉 차게 할 때)."""
import sys, numpy as np
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
im = Image.open(src).convert('RGB').resize((1024, 1024), Image.LANCZOS)
im.save(f'{out}/icon.png'); im.resize((512, 512), Image.LANCZOS).save(f'{out}/store_512.png')
a = np.asarray(im).astype(int)
# 배경 추정: 행마다 좌우 끝 24픽셀 평균을 좌우로 직선 보간
L = a[:, :24].mean(1); R = a[:, -24:].mean(1)
t = np.linspace(0, 1, 1024)[None, :, None]
bg = L[:, None, :] * (1 - t) + R[:, None, :] * t
diff = np.abs(a - bg).sum(2)
ys, xs = np.nonzero(diff > 60)
r = np.sqrt(((xs - 511.5) / 1024) ** 2 + ((ys - 511.5) / 1024) ** 2).max()  # 그림 폭 기준 반지름
scale = float(sys.argv[3]) if len(sys.argv) > 3 else min(0.667, (66 / 108 / 2) / r)  # 앞면 칸 폭 대비 그림 폭
n = int(round(1024 * scale)); pad = 1024 - n
small = np.asarray(im.resize((n, n), Image.LANCZOS))
left = pad // 2
fg = np.pad(small, ((left, pad - left), (left, pad - left), (0, 0)), mode='edge')
Image.fromarray(fg.astype('uint8')).save(f'{out}/foreground.png')
print(f'{src}: 내용 반지름 {r:.3f}, 축소 비율 {scale:.3f}')
