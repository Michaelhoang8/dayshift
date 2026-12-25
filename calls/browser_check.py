"""Plays "Who do you call first?" like a person would, on a computer and on a phone.

python calls/browser_check.py docs/who-first.html
FILM=docs/media/who-first.webp python calls/browser_check.py docs/who-first.html
"""

import io
import os
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright

url = Path(sys.argv[1]).resolve().as_uri()


def pick(page, which):
    for i in which:
        page.locator(".card").nth(i).click()


def look(page, width):
    wrong = []
    page.on("pageerror", lambda e: wrong.append(str(e)))
    page.goto(url)
    for _ in range(8):
        assert page.locator(".card").count() == 12 and page.is_disabled("#go")
        pick(page, range(7))  # only five are allowed
        assert page.locator(".card[aria-pressed=true]").count() == 5
        page.click("#go")
        assert page.locator(".stamp").count() == 12 and page.locator("#tally div").count() == 4
        page.click("#go")
    for n in (100, 1000, 5000):
        page.evaluate("n => { const e = document.getElementById('n'); e.value = n; e.dispatchEvent(new Event('input')) }", n)
        if n == 1000:
            assert "695" in page.inner_text("#l-app") and "59%" in page.inner_text("#l-both")
    assert page.evaluate("document.documentElement.scrollWidth") <= width
    assert not wrong, wrong


def film(browser, path):
    from PIL import Image

    frames, page = [], browser.new_page(viewport={"width": 1240, "height": 900})

    def shoot(n, wait=60):
        for _ in range(n):
            frames.append(Image.open(io.BytesIO(page.screenshot(type="jpeg", quality=92))).convert("RGB").resize((900, 653)))
            page.wait_for_timeout(wait)

    def slide(to, n=7):
        start = page.evaluate("scrollY")
        for k in range(1, n + 1):
            page.evaluate(f"scrollTo(0, {start + (to - start) * k / n})")
            shoot(1, 10)

    page.goto(url)
    shoot(8)
    slide(300)
    for i in (1, 2, 7, 4, 11):
        pick(page, [i])
        shoot(3)
    page.click("#go")
    shoot(12)
    slide(page.evaluate("document.querySelectorAll('section')[1].getBoundingClientRect().top + scrollY"))
    for n in (*range(1000, 100, -300), *range(100, 1100, 100)):
        page.evaluate("n => { const e = document.getElementById('n'); e.value = n; e.dispatchEvent(new Event('input')) }", n)
        shoot(2)
    frames[0].save(path, save_all=True, append_images=frames[1:], duration=[130] * (len(frames) - 1) + [2600], loop=0, quality=60, method=5)
    print(path, os.path.getsize(path) // 1024, "KB", len(frames), "frames")


with sync_playwright() as p:
    browser = p.chromium.launch()
    for width, height in ((1280, 900), (390, 844)):
        look(browser.new_page(viewport={"width": width, "height": height}), width)
        print(f"{width} wide: fine")
    if os.environ.get("FILM"):
        film(browser, os.environ["FILM"])
    browser.close()
