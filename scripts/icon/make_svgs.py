"""앱 아이콘 · 시작 화면 로고 SVG 만들기 — 웹 B2 아이콘(favicon.svg)의 성곽선 + 글자를 그대로 씀.
사용 (이 폴더에서):
  python3 make_svgs.py <웹 저장소>/src/main/resources/static/brand/favicon.svg
  swift render.swift light:1024 dark:1024 tinted:1024 launch:600 launch-dark:600
  → light/dark/tinted.png 은 AppIcon.appiconset, launch*.png 는 LaunchLogo.imageset 에 복사
"""
import re, sys
src = open(sys.argv[1]).read()
body = src[src.index('/>', src.index('<circle')) + 2:src.rindex('</svg>')]
body = re.sub(r'<!--.*?-->', '', body, flags=re.S)

def svg(bg, fg, scale, size=1024):
    b = body.replace('#f6f1e7', fg)
    rect = f'<rect width="200" height="200" fill="{bg}"/>' if bg else ''
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200" width="{size}" height="{size}">'
            f'{rect}<g transform="translate(100 100) scale({scale}) translate(-100 -100)">{b}</g></svg>')

open('light.svg', 'w').write(svg('#b4472a', '#f6f1e7', 0.9))      # 벽돌 바탕 + 종이색
open('dark.svg', 'w').write(svg('#1c1b1a', '#d9694a', 0.9))       # 먹색 바탕 + 밝은 벽돌
open('tinted.svg', 'w').write(svg('#000000', '#ffffff', 0.9))     # 색조: 흑백 (iOS 가 색을 입힘)
open('launch.svg', 'w').write(svg(None, '#b4472a', 1.0, 600))     # 시작 화면 로고 200pt @3x
open('launch-dark.svg', 'w').write(svg(None, '#d9694a', 1.0, 600))
