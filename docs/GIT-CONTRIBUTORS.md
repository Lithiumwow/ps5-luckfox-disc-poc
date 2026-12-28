# Why GitHub shows “Cursor Agent” (cursoragent)

GitHub’s **Contributors** list is built from **commit metadata**, not who you think wrote the code.

When commits are made from **Cursor / Grok Build**, the tool often appends:

```text
Co-authored-by: Grok Build <cursoragent@cursor.com>
```

GitHub maps that email to the **cursoragent** account, so it appears next to your name even when **Author** is you.

## Remove it from the repo page

1. **History on `main` today** should only show **Lithiumwow** as author; trailers were not kept on current commits.
2. If **cursoragent** still appears on the right sidebar, it is usually a **stale GitHub cache** from an older push. Hard-refresh (**Ctrl+F5**). Switch **Settings → General → Default branch** away from `main` and back if needed.
3. The [Contributors API](https://api.github.com/repos/Lithiumwow/ps5-luckfox-disc-poc/contributors) should list only you; the sidebar can lag.

## Stop it on future commits (this repo)

Once per clone:

```bash
git config core.hooksPath .githooks
```

On Windows (Git Bash) or Luckfox/Linux, ensure the hook is executable:

```bash
chmod +x .githooks/commit-msg
```

The hook strips `Co-authored-by: … Cursor …` before the commit is saved.

## Rewrite old history (only if trailers are still on `main`)

If `git log main --format=%B | grep -i co-authored-by` shows Cursor lines, rewrite and force-push (only if you are sure nothing else depends on old SHAs):

```bash
git filter-branch -f --msg-filter "sed '/^Co-authored-by:.*[Cc]ursor/d; /^Co-authored-by:.*cursoragent@/d'" main
git push --force-with-lease origin main
```

Then refresh the default branch as above.