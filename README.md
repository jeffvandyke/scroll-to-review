# scroll-to-review

Review a whole diff in Neovim with nothing but the mouse wheel.

![Scrolling through a diff with the mouse wheel: each notch jumps to the next change, and a change taller than the screen scrolls after a short pause](demo/scroll-to-review.gif)

## Why

A lot of times, when I'm working on code with a standup desk in front of a TV screen, it's
convenient to be able to step back with a wireless mouse in one hand, and pace around while I
review large changes to make sure that I have a decent understanding of what an AI model's done for
its task, just to stay aware of the codebase and provide feedback as needed with speech-to-text.
Right now, with this plugin, I can simply scroll my mouse and see all of the changes within a diff
(even changes that don't fit on a screen), in an easy-to-navigate way, scrolling through all hunks
loaded into the quickfix list, which is even faster than keyboard navigation with unimpaired's
`[q`, `]q` bindings (built into Neovim since 0.11). Maybe you'll find it useful as well!

## Quick start

1. Install the plugin.
2. Put your changes in the quickfix list, with [the script below](#from-a-git-diff-to-the-quickfix-list)
   or with [gitsigns](https://github.com/lewis6991/gitsigns.nvim): `:Gitsigns setqflist all`.
3. `:SS` and scroll. `:SS` again gives the wheel back. You can [rename it or add a key](#install).

It works on any quickfix list (search results, diagnostics), one entry per notch.

## Install

Needs Neovim 0.10 or newer (tested on 0.10 and 0.13) with the mouse enabled, which is the default. No
dependencies, and no configuration needed.

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{ "jeffvandyke/scroll-to-review" }
```

To rename the command (`:SS` by default) or add a key that does the same (there is none by
default), set either or both:

```lua
{ "jeffvandyke/scroll-to-review", opts = { command = "Review", key = "<leader>ss" } }
```

With Neovim's own packages:

```sh
git clone https://github.com/jeffvandyke/scroll-to-review \
  ~/.local/share/nvim/site/pack/plugins/start/scroll-to-review
```

and, for those options, in your `init.lua`:

```lua
require("scroll-to-review").setup({ command = "Review", key = "<leader>ss" })
```

## From a git diff to the quickfix list

Save this as `review` somewhere on your `PATH` and make it executable. `review` opens your
uncommitted work; `review "$(git merge-base main HEAD)"` opens everything on your branch.

<!-- review-script -->
```sh
#!/bin/sh
# review [<commit>]: open everything changed since <commit> in Neovim, one quickfix entry
# per hunk. The default, HEAD, is your uncommitted work. Untracked files count as new.
# Changes with no line to jump to are listed too, and the wheel skips them.
base=${1:-HEAD}
cd "$(git rev-parse --show-toplevel)" || exit 1
git rev-parse --verify --quiet "$base^{commit}" >/dev/null ||
  { echo "review: no commit '$base'" >&2; exit 1; }

hunks() {
  git -c core.quotepath=off diff -U0 --no-renames --no-ext-diff --no-textconv --no-color \
    --src-prefix=a/ --dst-prefix=b/ "$@"
}

qf=$(mktemp) || exit 1
{
  hunks "$base"
  git -c core.quotepath=off ls-files --others --exclude-standard |
    while IFS= read -r f; do
      case $f in
        */) echo "diff --git a/$f b/$f" ;; # a repository inside this one
        *) hunks --no-index -- /dev/null "$f" ;;
      esac
    done
} | awk '
  # A binary file, a mode change or an empty file has no "@@" line to make an entry from.
  function unlisted() { if (name != "") print "no lines to show: " name; name = "" }
  END                  { unlisted() }
  /^diff /             { unlisted(); header = 1; name = substr($0, 14, (length($0) - 16) / 2) }
  header && /^--- a\// { gone = substr($0, 7); sub(/\t$/, "", gone) }
  header && /^\+\+\+ / {
    file = substr($0, 7); sub(/\t$/, "", file)
    if ($2 == "/dev/null") { print "deleted: " gone; file = name = "" }
  }
  /^@@ / {
    header = 0
    name = ""
    if (file == "") next
    # A lockfile only needs to be seen to have changed: one entry.
    if (file ~ /(\.lock|-lock\.(json|yaml)|go\.sum)$/ && seen[file]++) next
    split($2, before, ","); split($3, after, ",")
    removed = (before[2] == "" ? 1 : before[2]); added = (after[2] == "" ? 1 : after[2])
    line = substr(after[1], 2) + 0
    context = $0; sub(/^@@[^@]*@@ ?/, "", context)
    printf "%s:%d:hunk +%d -%d %s\n", file, (line < 1 ? 1 : line), added, removed, context
  }' >"$qf"

if [ -s "$qf" ]; then
  nvim -q "$qf" -c 'copen | wincmd p' -c 'silent! lua require("scroll-to-review").toggle()'
else
  echo "review: nothing changed since $base"
fi
rm -f "$qf"
```

With gitsigns installed, `:Gitsigns change_base <commit> true` marks the changed lines against the
same commit.

## How it works

While `:SS` is on, one notch of the wheel is one quickfix entry: down for the next, up for the
previous. The wheel only does something else for a **tall** hunk, one that can't be on screen all at
once:

- It opens with its first line near the top.
- Keep spinning and you pass it like any other entry.
- Rest for 0.4 seconds and the wheel now scrolls it, as far per notch as it normally would.
- It moves to the next entry once the hunk's end is above mid-screen, or if you rest again with the
  end in view.
- Upwards is the mirror image. Stepping back onto a tall hunk shows its end, so you read up through
  it as if the whole review were one long document.

The plugin learns a hunk's height from the entry's `end_lnum`, or from its text: `hunk +12 -3`
(the script above) or `Added (-10,0 +11,12)` (gitsigns). Any other entry counts as one line.

## Edge cases handled

- **Several events per notch.** Some terminals send three; events within 10 ms are one notch.
- **Slow steps.** Opening a large file doesn't turn one notch into two.
- **Where does it end?** A hunk that ends on the bottom row of the screen doesn't count as read: one
  more notch shows what follows, a blank row or the next line.
- **Hunks near the top of a file** can't be pushed down to mid-screen, so scrolling up steps back
  once the view can't go higher.
- **Wrapped lines** count by the screen rows they take.
- **Several hunks in one file** are each their own stop.
- In the script: untracked files, names with spaces, and lockfiles (one entry each). Deleted,
  binary and empty files and mode changes are listed, and skipped by the wheel.
- **Your own wheel mappings** come back when you turn it off.

## Limits

- While it is on, the wheel reviews wherever the pointer is; it won't scroll other windows.
- At the first and last entry there is nowhere to step to.
- It follows the quickfix list, not location lists.
- The two timings, `PAUSE_MS` and `BURST_MS`, are constants at the top of
  [`wheel.lua`](lua/scroll-to-review/wheel.lua).

## Development

```sh
nvim -l tests/run.lua    # tests: Neovim and git only
python3 demo/record.py   # re-record the demo: needs Pillow, msgpack and gitsigns.nvim
```

## Contributing and license

Adapt it as you like; issues and pull requests are welcome. [MIT licensed](LICENSE).
