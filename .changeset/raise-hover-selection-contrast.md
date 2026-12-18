---
'@inmediam/ui': minor
---

Raise the contrast of hover and selected states: `Button` outline, secondary and ghost hover to `bg-quaternary` with `text-primary` (outline text defaults to `text-secondary`), `TableRow` hover to `bg-quaternary` (header rows keep no hover), sidebar surfaces mapped to the semantic tokens (`--sidebar-background` → `--bg-secondary`, `--sidebar-accent` → `--bg-quaternary`), the active sidebar item rendered as a `bg-primary` card outlined with `border-primary`, and the outline `Badge` filled with `bg-primary` so its border stays visible over the new row hover
