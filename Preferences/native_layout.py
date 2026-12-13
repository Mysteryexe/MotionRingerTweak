"""Build the stock Preferences layout when the optional theme is absent."""
from pathlib import Path
import plistlib
import sys

target = Path(sys.argv[1])
root = plistlib.loads(Path("Resources/Root.plist").read_bytes())
items = []
for item in root["items"]:
    item.pop("cellClass", None)
    if item["cell"] == "PSSliderCell":
        items.append(dict(cell="PSGroupCell", label=item["label"],
                          footerText=item.pop("motionSliderDescription")))
        item["showValue"] = True
    items.append(item)
root["items"] = items
target.write_bytes(plistlib.dumps(root, sort_keys=False))
