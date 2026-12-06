#!/usr/bin/env python3
"""Rough Luau block-balance checker (no Luau toolchain available in CI sandbox).
Counts openers (function/if/for/while/do/repeat) vs closers (end/until), ignoring strings and comments."""
import re, sys, pathlib

def strip(src):
    src = re.sub(r'--\[(=*)\[.*?\]\1\]', '', src, flags=re.S)
    src = re.sub(r'\[(=*)\[.*?\]\1\]', '""', src, flags=re.S)
    src = re.sub(r'--[^\n]*', '', src)
    src = re.sub(r'"(\\.|[^"\\\n])*"', '""', src)
    src = re.sub(r"'(\\.|[^'\\\n])*'", "''", src)
    src = re.sub(r'`(\\.|[^`\\])*`', '""', src)
    return src

def check(path):
    s = strip(pathlib.Path(path).read_text())
    toks = re.findall(r'\b(function|if|for|while|do|repeat|end|until|then|elseif)\b|([(){}\[\]])', s)
    stack = []
    pairs = {')': '(', '}': '{', ']': '['}
    pending_do = 0
    for kw, br in toks:
        if br:
            if br in '({[':
                stack.append(br)
            else:
                if not stack or stack[-1] != pairs[br]:
                    return f"bracket mismatch at {br}"
                stack.pop()
            continue
        if kw in ('function', 'if', 'repeat'):
            stack.append(kw)
        elif kw in ('for', 'while'):
            stack.append(kw); pending_do += 1
        elif kw == 'do':
            if pending_do:
                pending_do -= 1
            else:
                stack.append('do')
        elif kw == 'end':
            if not stack or stack[-1] in ('(', '{', '[', 'repeat'):
                return "unexpected end"
            stack.pop()
        elif kw == 'until':
            if not stack or stack[-1] != 'repeat':
                return "unexpected until"
            stack.pop()
    if stack:
        return f"unclosed: {stack[-5:]}"
    return None

bad = 0
for p in sys.argv[1:] or [str(x) for x in pathlib.Path('src').rglob('*.luau')]:
    err = check(p)
    if err:
        bad += 1
        print(f"{p}: {err}")
print("ok" if not bad else f"{bad} file(s) with problems")
sys.exit(1 if bad else 0)
