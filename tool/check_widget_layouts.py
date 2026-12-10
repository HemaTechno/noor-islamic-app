#!/usr/bin/env python3
"""Guards the widget layouts against a class RemoteViews refuses to inflate.

RemoteViews inflates with a LayoutInflater filter that only allows classes carrying the
@RemoteView annotation. A plain View or a Space in a widget layout throws
"InflateException: Class not allowed to be inflated" inside the launcher, and the home
screen shows "Problem loading widget" instead of the card. That is not a crash in this app,
so nothing here would notice: this check does.
"""
import glob
import re
import sys

ALLOWED = {
    "TextView", "ImageView", "ImageButton", "Button", "Chronometer", "TextClock",
    "ProgressBar", "FrameLayout", "LinearLayout", "RelativeLayout", "GridLayout",
    "ListView", "GridView", "StackView", "ViewFlipper", "AdapterViewFlipper",
    "ViewStub", "AnalogClock", "include", "merge",
}

def main() -> int:
    bad = False
    for path in sorted(glob.glob("android/app/src/main/res/layout/widget_*.xml")):
        src = open(path, encoding="utf-8").read()
        src = re.sub(r"<!--.*?-->", "", src, flags=re.S)  # comments are not inflated
        tags = set(re.findall(r"<([A-Za-z][A-Za-z0-9_.]*)", src))
        offenders = sorted(tags - ALLOWED)
        if offenders:
            bad = True
            print(f"{path}: not inflatable in a widget: {', '.join(offenders)}")
    if bad:
        print("Widget layouts must use only @RemoteView classes (use ImageView or TextView "
              "where a plain View or Space was meant).")
        return 1
    print("widget layouts: every tag is RemoteViews-safe")
    return 0

if __name__ == "__main__":
    sys.exit(main())
