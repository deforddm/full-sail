#!/usr/bin/env python3
"""Fails the build when a dictionary in a script uses the same text key twice
(the game engine refuses to load such a script, and the parser check does not notice)."""
import sys

bad = 0
for path in sys.argv[1:]:
    text = open(path, encoding="utf-8").read()
    stack = []
    i, line = 0, 1
    n = len(text)
    while i < n:
        c = text[i]
        if c == "\n":
            line += 1
        elif c == "#":
            while i < n and text[i] != "\n":
                i += 1
            continue
        elif c == '"':
            if text.startswith('"""', i):
                end = text.find('"""', i + 3)
                end = n if end < 0 else end + 3
                line += text.count("\n", i, end)
                i = end
                continue
            j = i + 1
            while j < n and text[j] != '"':
                j += 2 if text[j] == "\\" else 1
            key = text[i + 1:j]
            k = j + 1
            while k < n and text[k] in " \t":
                k += 1
            if stack and k < n and text[k] == ":" and stack[-1] is not None:
                if key in stack[-1]:
                    print("%s:%d: key \"%s\" is used twice in one dictionary" % (path, line, key))
                    bad += 1
                stack[-1].add(key)
            i = j + 1
            continue
        elif c == "{":
            stack.append(set())
        elif c in "[(":
            stack.append(None)
        elif c in "}])":
            if stack:
                stack.pop()
        i += 1
sys.exit(1 if bad else 0)
