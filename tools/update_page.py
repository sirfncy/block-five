"""Skriver version, storlek och nyheter på nedladdningssidan. Används av tools/release.sh."""
import datetime, html, json, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
notes = html.escape(sys.argv[1])
v = json.loads((ROOT / "version.json").read_text())
ver, name = v["version"], html.escape(v["name"])
mb = {k: round((ROOT / "build" / f"block-five-{k}.zip").stat().st_size / 1e6) for k in ("windows", "mac")}
today = datetime.date.today()
date = f"{today.day} {'januari februari mars april maj juni juli augusti september oktober november december'.split()[today.month - 1]} {today.year}"
url = "https://github.com/sirfncy/block-five/releases/latest/download/block-five-%s.zip"
top = f"""<p class="ver">Version {ver} – {name}</p>
<div class="dl">
<a href="{url % 'windows'}">Ladda ner för Windows<small>{mb['windows']} MB</small></a>
<a href="{url % 'mac'}">Ladda ner för Mac<small>{mb['mac']} MB</small></a>
</div>"""
p = ROOT / "docs" / "index.html"
s = p.read_text()
s = re.sub(r"<!--VER-->.*?<!--/VER-->", lambda _: f"<!--VER-->{top}<!--/VER-->", s, flags=re.S)
s = re.sub(rf"<li><b>{re.escape(ver)} .*?</li>\n", "", s)
s = s.replace("<!--LOG-->\n", f"<!--LOG-->\n<li><b>{ver} – {name}</b>, {date}. {notes}</li>\n")
p.write_text(s)
