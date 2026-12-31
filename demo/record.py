#!/usr/bin/env python3
"""Records demo/scroll-to-review.gif: drives Neovim as its UI, renders each screen, and draws
a mouse beside it so the wheel can be seen. Needs Pillow, msgpack and gitsigns.nvim."""

import os
import re
import shutil
import subprocess
import tempfile
import threading
import time
from pathlib import Path

import msgpack
from PIL import Image, ImageDraw, ImageFont

DEMO = Path(__file__).resolve().parent
COLS, ROWS = 92, 30
CELL_W, CELL_H = 9, 19
PANEL_H, PAD = 76, 10
FONTS = Path("/usr/share/fonts/TTF")
MONO = ImageFont.truetype(str(FONTS / "DejaVuSansMono.ttf"), 15)
BOLD = ImageFont.truetype(str(FONTS / "DejaVuSansMono-Bold.ttf"), 15)
CAPTION = ImageFont.truetype(str(FONTS / "DejaVuSans-Bold.ttf"), 21)


class Nvim:
    """A child Neovim that we are the screen of."""

    def __init__(self, args, cwd):
        self.proc = subprocess.Popen(["nvim", "--embed", *args], cwd=cwd,
                                     stdin=subprocess.PIPE, stdout=subprocess.PIPE)
        self.grid = [[(" ", 0)] * COLS for _ in range(ROWS)]
        self.attrs, self.default, self.cursor = {0: {}}, (0xE0E2EA, 0x14161B), (0, 0)
        self.lock, self.replies, self.msgid = threading.Lock(), {}, 0
        threading.Thread(target=self._read, daemon=True).start()

    def _read(self):
        unpacker = msgpack.Unpacker(raw=False, strict_map_key=False)
        while chunk := self.proc.stdout.read1(65536):
            unpacker.feed(chunk)
            for message in unpacker:
                if message[0] == 1:
                    self.replies[message[1]] = message[2:]
                elif message[0] == 2 and message[1] == "redraw":
                    with self.lock:
                        for name, *calls in message[2]:
                            for call in calls:
                                self._redraw(name, call)

    def _redraw(self, name, args):
        if name == "grid_line":
            _, row, col, cells = args[:4]
            attr = 0
            for cell in cells:
                attr = cell[1] if len(cell) > 1 else attr
                for _ in range(cell[2] if len(cell) > 2 else 1):
                    self.grid[row][col] = (cell[0], attr)
                    col += 1
        elif name == "grid_scroll":
            _, top, bot, left, right, rows, _ = args
            order = range(top, bot - rows) if rows > 0 else range(bot - 1, top - rows - 1, -1)
            for row in order:
                self.grid[row][left:right] = self.grid[row + rows][left:right]
        elif name == "grid_clear":
            self.grid = [[(" ", 0)] * COLS for _ in range(ROWS)]
        elif name == "hl_attr_define":
            self.attrs[args[0]] = args[1]
        elif name == "default_colors_set":
            self.default = (args[0], args[1])
        elif name == "grid_cursor_goto":
            self.cursor = (args[1], args[2])

    def call(self, method, *params):
        self.msgid += 1
        msgid = self.msgid
        self.proc.stdin.write(msgpack.packb([0, msgid, method, list(params)]))
        self.proc.stdin.flush()
        while msgid not in self.replies:
            time.sleep(0.002)
        error, result = self.replies.pop(msgid)
        if error:
            raise RuntimeError(error)
        return result

    def screen(self):
        image = Image.new("RGB", (COLS * CELL_W, ROWS * CELL_H), rgb(self.default[1]))
        draw = ImageDraw.Draw(image)
        with self.lock:
            for r, line in enumerate(self.grid):
                for c, (char, attr) in enumerate(line):
                    hl = self.attrs.get(attr, {})
                    fg, bg = hl.get("foreground", self.default[0]), hl.get("background", self.default[1])
                    if hl.get("reverse") != ((r, c) == self.cursor or None):
                        fg, bg = bg, fg
                    x, y = c * CELL_W, r * CELL_H
                    draw.rectangle([x, y, x + CELL_W - 1, y + CELL_H - 1], fill=rgb(bg))
                    if char.strip():
                        draw.text((x, y), char, font=BOLD if hl.get("bold") else MONO, fill=rgb(fg))
        return image


def rgb(value):
    return (value >> 16 & 255, value >> 8 & 255, value & 255)


def compose(screen, caption, direction):
    """The screen, with a caption and a mouse whose wheel lights up while it turns."""
    width = screen.width + 2 * PAD
    image = Image.new("RGB", (width, screen.height + PANEL_H + PAD), (36, 39, 48))
    image.paste(screen, (PAD, PAD))
    draw = ImageDraw.Draw(image)
    top = screen.height + PAD + 6
    lit, dim = (255, 203, 87), (110, 116, 132)
    x = width - 92
    draw.rounded_rectangle([x, top, x + 42, top + 62], radius=19, outline=(190, 196, 210), width=2)
    draw.line([x + 21, top + 2, x + 21, top + 26], fill=(190, 196, 210), width=2)
    draw.rounded_rectangle([x + 16, top + 9, x + 26, top + 27], radius=5, fill=lit if direction else dim)
    draw.polygon([(x + 62, top + 8), (x + 52, top + 24), (x + 72, top + 24)], fill=lit if direction == "up" else dim)
    draw.polygon([(x + 62, top + 54), (x + 52, top + 38), (x + 72, top + 38)], fill=lit if direction == "down" else dim)
    draw.text((PAD + 6, top + 20), caption, font=CAPTION, fill=(236, 238, 244))
    return image


def sample_repo(root):
    """The invented project, with its changes uncommitted."""
    repo = root / "bookshelf"
    shutil.copytree(DEMO / "sample/before", repo)

    def git(*args):
        subprocess.run(["git", "-c", "user.name=demo", "-c", "user.email=demo@example.com", *args],
                       cwd=repo, check=True, capture_output=True)

    git("init", "-q")
    git("add", "-A")
    git("commit", "-qm", "before")
    shutil.copytree(DEMO / "sample/after", repo, dirs_exist_ok=True)
    git("add", "-A")
    return repo


def quickfix(root, repo):
    """Runs the README's script with a stand-in nvim, so the demo shows what it produces."""
    script = re.search(r"<!-- review-script -->\n```sh\n(.*?)\n```", (DEMO.parent / "README.md").read_text(), re.S)
    (root / "review").write_text(script.group(1))
    (root / "nvim").write_text(f'#!/bin/sh\ncp "$2" "{root}/qf"\n')
    (root / "nvim").chmod(0o755)
    subprocess.run(["sh", str(root / "review")], cwd=repo, check=True,
                   env={**os.environ, "PATH": f"{root}:{os.environ['PATH']}"})
    return root / "qf"


def main():
    root = Path(tempfile.mkdtemp())
    repo = sample_repo(root)
    nvim = Nvim(["--clean", "-u", str(DEMO / "init.lua"), "-n", "-q", str(quickfix(root, repo)),
                 "-c", "call setqflist([], 'a', {'title': 'changes'})",
                 "-c", "copen 6 | wincmd p", "-c", "silent SS"], repo)
    nvim.call("nvim_ui_attach", COLS, ROWS, {"ext_linegrid": True, "rgb": True})
    time.sleep(2)

    frames, durations = [], []
    caption = ""

    def show(seconds, direction=None):
        frames.append(compose(nvim.screen(), caption, direction))
        durations.append(int(seconds * 1000))

    def hold(seconds):
        time.sleep(seconds)
        show(seconds)

    def wheel(direction, then=0.6, times=1):
        for _ in range(times):
            nvim.call("nvim_input_mouse", "wheel", direction, "", 0, 5, 5)
            time.sleep(0.16)
            show(0.16, direction)
            time.sleep(max(then - 0.16, 0.05))
            show(max(then - 0.16, 0.05))

    def entry():
        return nvim.call("nvim_eval", "getqflist({'idx':0}).idx")

    tall = next(i for i, item in enumerate(nvim.call("nvim_eval", "getqflist()"), 1)
                if nvim.call("nvim_eval", f"bufname({item['bufnr']})") == "search.lua")

    caption = "Your diff, in the quickfix list"
    hold(1.8)
    caption = "Each notch of the wheel: the next change"
    while entry() < tall - 1:
        wheel("down", 0.75)
    wheel("down", 0.3)
    caption = "This one is taller than the screen..."
    hold(1.6)
    caption = "...rest a moment, and the wheel scrolls it"
    wheel("down", 0.3, 6)
    hold(0.6)
    caption = "Up and down, as you like"
    wheel("up", 0.3, 4)
    hold(0.4)
    wheel("down", 0.3, 4)
    caption = "Read to the end (note the blank row)"
    end = "line('w$') == line('$') && screenpos(0, line('$'), 1).row < win_screenpos(0)[0] + winheight(0) - 2"
    while not nvim.call("nvim_eval", end):
        wheel("down", 0.3)
    hold(1.4)
    caption = "One more notch: on to the next change"
    wheel("down", 1.6)
    caption = "Spin back just as easily"
    while entry() > 1:
        wheel("up", 0.3)
    hold(0.8)
    caption = "Review a whole diff with one finger"
    hold(2.2)

    nvim.proc.kill()
    shutil.rmtree(root)
    palette = [f.quantize(colors=128, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE) for f in frames]
    out = DEMO / "scroll-to-review.gif"
    palette[0].save(out, save_all=True, append_images=palette[1:], duration=durations, loop=0, optimize=True)
    print(f"{out.name}: {len(frames)} frames, {sum(durations) / 1000:.0f} s, {out.stat().st_size / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
