# How the disk image window looks. Used by scripts/package.sh through dmgbuild.
# The icon positions must match scripts/make_dmg_background.swift.
app = defines["app"]
name = app.rsplit("/", 1)[-1]

files = [app]
symlinks = {"Applications": "/Applications"}
icon = "Resources/AppIcon.icns"
background = defines["background"]
format = "ULMO"  # small, and opens on macOS 10.15 or later

window_rect = ((200, 160), (660, 420))
default_view = "icon-view"
show_status_bar = show_tab_view = show_toolbar = show_pathbar = show_sidebar = False
icon_size = 128
text_size = 13
icon_locations = {name: (175, 200), "Applications": (485, 200)}
