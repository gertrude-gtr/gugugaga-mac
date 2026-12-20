"""Build or check the Finder layout on a private, locally mounted disk image."""
import os
from pathlib import Path
import sys

from ds_store import DSStore
from mac_alias import Alias, Bookmark
from mac_alias.bookmark import (
    URL, kBookmarkVolumePath, kBookmarkVolumeURL, kBookmarkVolumeProperties,
    kBookmarkPath, kBookmarkCNIDPath, kBookmarkContainingFolder,
)

operation, volume = sys.argv[1:3]
root = Path(volume).resolve()
app, link = "咕咕嘎嘎.app", "Applications"
background = ".background/Install.tiff"
positions = {app: (184, 201), link: (496, 201)}
bounds = "{{180, 120}, {680, 452}}"

if not os.path.ismount(root) or not (root / app).is_dir() or os.readlink(root / link) != "/Applications":
    sys.exit("Unexpected installer volume")
if operation == "write":
    alias = Alias.for_file(str(root / background))
    # Only the public volume name may travel with the alias, never the staging path.
    mount = Path("/Volumes/咕咕嘎嘎")
    alias.volume.posix_path = bytes(mount)
    bookmark = Bookmark.for_file(str(root / background))
    bookmark[kBookmarkVolumePath] = str(mount)
    bookmark[kBookmarkVolumeURL] = URL(mount.as_uri() + "/")
    # mac_alias assumes a fixed drive. A disk image needs its own volume flags.
    # Copy just the flags, never the build host's complete bookmark.
    native = Bookmark.from_bytes(Path(sys.argv[3]).read_bytes())
    bookmark[kBookmarkVolumeProperties] = native[kBookmarkVolumeProperties]
    bookmark[kBookmarkPath] = list(mount.parts[1:]) + bookmark[kBookmarkPath]
    bookmark[kBookmarkCNIDPath] = [mount.parent.stat().st_ino, root.stat().st_ino] + bookmark[kBookmarkCNIDPath]
    bookmark.tocs[0][1].pop(kBookmarkContainingFolder, None)
    with DSStore.open(str(root / ".DS_Store"), "w+") as db:
        db["."]["bwsp"] = dict(
            WindowBounds=bounds, ShowStatusBar=False, ShowToolbar=False,
            ShowTabView=False, ShowSidebar=False, ShowPathbar=False,
            ShowedPreviewPane=False, SidebarWidth=0,
        )
        db["."]["icvp"] = dict(
            viewOptionsVersion=1, arrangeBy="none", backgroundType=2,
            backgroundColorRed=1.0, backgroundColorGreen=1.0, backgroundColorBlue=1.0,
            backgroundImageAlias=alias.to_bytes(), gridOffsetX=0.0, gridOffsetY=0.0,
            gridSpacing=100.0, iconSize=112.0, textSize=13.0, labelOnBottom=True,
            showIconPreview=True, showItemInfo=False, scrollPositionX=0.0, scrollPositionY=0.0,
        )
        db["."]["pBBk"] = bookmark
        db["."]["vSrn"] = ("long", 1)
        db["."]["icvl"] = ("type", b"icnv")
        for name, location in positions.items():
            db[name]["Iloc"] = location
elif operation != "check":
    sys.exit("Expected write or check")

with DSStore.open(str(root / ".DS_Store"), "r") as db:
    view = db["."]["icvp"]
    data = view["backgroundImageAlias"] + db["."]["pBBk"].to_bytes()
    if (db["."]["bwsp"]["WindowBounds"] != bounds
        or view["iconSize"] != 112 or view["backgroundType"] != 2
        or any(db[name]["Iloc"] != spot for name, spot in positions.items())
        or b"/Users/" in data or b"/private/" in data or b"/var/folders/" in data
        or (root / background).stat().st_size == 0
        or {f.name for f in root.iterdir() if not f.name.startswith(".")} != set(positions)):
        sys.exit("Invalid layout or unexpected files")
print("PASS · Finder layout, background, application and Applications link")
