#!/usr/bin/env python3
"""Add or replace one platform's <item> in appcast.xml.

Adapted from Orthanc's script of the same name. Any entry for the same
sparkle:os is removed first, so publishing a platform again replaces its
entry and leaves the other platform's alone.

macOS:
  update_appcast.py --appcast appcast.xml --os macos --version 1.10.0 \
    --build 16 --ed-signature "..." --pub-date "..." --url "..." --length N

Windows:
  update_appcast.py --appcast appcast.xml --os windows --version 1.10.0 \
    --full-version 1.10.0+16 --dsa-signature "..." --pub-date "..." \
    --url "..." --length N

--full-version must equal the built exe's ProductVersion (pubspec.yaml's
version field): WinSparkle compares against that, not --version.
"""

import argparse
import sys
import xml.etree.ElementTree as ET

SPARKLE_NS = "http://www.andymatuschak.org/xml-namespaces/sparkle"
ET.register_namespace("sparkle", SPARKLE_NS)

REQUIRED = {
    "macos": ("build", "ed_signature"),
    "windows": ("full_version", "dsa_signature"),
}


def sparkle(name):
    return f"{{{SPARKLE_NS}}}{name}"


def parse_arguments():
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("--os", required=True, choices=sorted(REQUIRED))
    for name in ("--appcast", "--version", "--pub-date", "--url", "--length"):
        parser.add_argument(name, required=True)
    for name in ("--build", "--ed-signature", "--full-version", "--dsa-signature",
                 "--minimum-system"):
        parser.add_argument(name)
    args = parser.parse_args()
    missing = [n for n in REQUIRED[args.os] if not getattr(args, n)]
    if missing:
        flags = ", ".join("--" + n.replace("_", "-") for n in missing)
        parser.error(f"--os {args.os} also needs {flags}")
    return args


def build_item(args):
    item = ET.Element("item")
    ET.SubElement(item, "title").text = f"Version {args.version}"
    if args.os == "macos":
        ET.SubElement(item, sparkle("version")).text = args.build
        ET.SubElement(item, sparkle("shortVersionString")).text = args.version
    ET.SubElement(item, "pubDate").text = args.pub_date
    if args.minimum_system:
        ET.SubElement(item, sparkle("minimumSystemVersion")).text = args.minimum_system
    enclosure = ET.SubElement(item, "enclosure", url=args.url)
    if args.os == "macos":
        enclosure.set(sparkle("edSignature"), args.ed_signature)
    else:
        enclosure.set(sparkle("dsaSignature"), args.dsa_signature)
        enclosure.set(sparkle("version"), args.full_version)
    enclosure.set(sparkle("os"), args.os)
    enclosure.set("length", args.length)
    enclosure.set("type", "application/octet-stream")
    return item


def is_for(item, system):
    enclosure = item.find("enclosure")
    return enclosure is not None and enclosure.get(sparkle("os")) == system


def main():
    args = parse_arguments()
    tree = ET.parse(args.appcast)
    channel = tree.getroot().find("channel")
    if channel is None:
        print(f"error: no <channel> in {args.appcast}", file=sys.stderr)
        return 1
    for item in [i for i in channel.findall("item") if is_for(i, args.os)]:
        channel.remove(item)
    channel.append(build_item(args))
    ET.indent(tree, space="    ")
    tree.write(args.appcast, encoding="UTF-8", xml_declaration=True)
    with open(args.appcast, "a", encoding="utf-8", newline="\n") as feed:
        feed.write("\n")
    print(f"==> {args.appcast}: {args.os} {args.version}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
