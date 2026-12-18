---
'@inmediam/ui': patch
---

Revert the 8.2.0 palette changes: remove the `bg-tertiary-alt` token and restore the light `--bg-success`, the `--sidebar-*` tokens, the sidebar active item and the outline button to their 8.1.0 values; the secondary and ghost button contrast from 8.2.0 stays. Darken the light `--sidebar-accent` to `240 4.8% 93%`, move the table row hover to `bg-tertiary`, keep the table header out of the row hover and drop the always-on dark line of `SidebarRail`
