"""Jämför vad tre datorer såg vid samma speltid. Används av tools/net_test.sh."""
import json, math, statistics as st, sys
d = {r: json.load(open(f"{sys.argv[1]}/{r}.json")) for r in ("host", "a", "b")}
bad = 0


def ok(c, t):
    global bad
    bad += not c
    print(("  ok    " if c else "  FEL   ") + t)


ok(d["host"]["builds"] == d["a"]["builds"] == d["b"]["builds"], "alla har samma fyra byggen")
ok(d["host"]["colors"] == d["a"]["colors"] == d["b"]["colors"] and len(set(d["host"]["colors"])) == 4, f"samma färger överallt, ingen dubblett {d['host']['colors']}")
err, front, zd, parts = [], [], [], []
for viewer in d:
    for t, s in d[viewer]["t"].items():
        for i, c in s["cars"].items():
            if not c[5]:
                continue
            for owner in d:
                o = d[owner]["t"].get(t)
                if o and not o["cars"][i][5]:
                    dt = s["time"] - o["time"]
                    e = math.dist(c[:3], o["cars"][i][:3])
                    err.append((max(0, e - abs(dt * c[6])), viewer, i, t))
                    parts.append(abs(c[4] - o["cars"][i][4]))
        h = d["host"]["t"].get(t)
        if viewer != "host" and h:
            front.append(abs(s["front"] - h["front"]))
            zd.append(abs(s["z"] - h["z"]))
v = sorted(e[0] for e in err)
print(f"     {len(v)} jämförelser: bilens läge fel median {st.median(v):.2f} m, 95 % {v[int(len(v)*.95)]:.2f} m, värst {max(err)}")
print(f"     svärmfront fel median {st.median(front):.2f} m, max {max(front):.2f} m. Zombieantal skiljer i snitt {st.mean(zd):.2f}. Delar skiljer i snitt {st.mean(parts):.3f}")
ok(len(v) > 150 and st.median(v) < 0.7 and v[int(len(v) * .95)] < 3.0, "bilarna syns på rätt ställe hos de andra")
ok(st.median(front) < 1.0, "svärmen är på samma plats hos alla")
ok(st.mean(zd) < 1.5 and st.mean(parts) < 0.3, "zombies och tappade delar stämmer")
last = max(set(d["host"]["t"]) & set(d["a"]["t"]), key=float)
b = [d[r]["t"][last]["broken"] for r in ("host", "a")]
ok(abs(b[0] - b[1]) <= 1 and b[0] > 0, f"samma trasiga stolpar och skyltar hos värd och klient {b}")
b = [d[r]["t"][last]["booms"] for r in ("host", "a")]
ok(abs(b[0] - b[1]) <= 1 and min(b) >= 4, f"samma sprängfat har smällt hos värd och klient {b}")
sys.exit(bool(bad))
