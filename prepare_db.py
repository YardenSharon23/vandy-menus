#!/usr/bin/env python3
"""
Python twin of prepare-db.ps1, for the cloud routine (no PowerShell needed).

Downloads the published menus from GitHub Pages and splits them into one compact JSON
file per dining hall per day, ready to load into the Plate Log artifact's database
(collection "menus", doc id "<date>__<hallId>"), plus one "hours" document.

Usage: python3 prepare_db.py [--out db-upload]
Prints a JSON manifest: [{doc_id, file, date, hallId, items, kb}]
"""
import argparse, json, os, shutil, urllib.request

BASE = "https://yardensharon23.github.io/vandy-menus/menus"
SHORT = {1: "Rand", 2: "Commons", 3: "Kissam", 11: "EBI", 20: "Rothschild", 21: "Carmichael",
         19: "Zeppos", 4: "The Pub", 22: "West End Bagel", 17: "Local Java"}


HERE = os.path.dirname(os.path.abspath(__file__))
DOCS = os.path.join(HERE, "docs")


def get(url):
    # The same files GitHub Pages serves are committed in this repo's docs/ folder by the scrape Action, so read
    # them straight from the checkout when they're there (cloud sandboxes may not reach github.io); else download.
    rel = url.split("/vandy-menus/", 1)[-1]
    local = os.path.join(DOCS, *rel.split("/"))
    if os.path.isfile(local):
        with open(local, encoding="utf-8-sig") as f:
            return json.load(f)
    req = urllib.request.Request(url, headers={"User-Agent": "plate-log-menu-loader"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read().decode("utf-8-sig"))


def compact(h):
    """One hall's meals in the database's compact form; items without calories are left out."""
    meals = []
    for m in h.get("meals", []):
        items = []
        for i in m.get("items", []):
            if i.get("calories") is None:
                continue
            o = {"n": i.get("name"), "s": i.get("station"), "v": i.get("serving"), "k": i.get("calories"),
                 "p": i.get("protein_g"), "c": i.get("carbs_g"), "f": i.get("fat_g")}
            if i.get("grams") is not None: o["g"] = i["grams"]
            if i.get("fiber_g"): o["fi"] = i["fiber_g"]
            if i.get("sugar_g"): o["su"] = i["sugar_g"]
            if i.get("sodium_mg"): o["na"] = i["sodium_mg"]
            if i.get("tags"): o["t"] = ",".join(i["tags"])
            items.append(o)
        if items:
            meals.append({"meal": m.get("meal"), "items": items})
    return meals


def load_last():
    """The last menu each place posted ({hallId: {date, meals}}), kept in docs/menus/last.json by the scrape Action."""
    try:
        return {int(k): v for k, v in get(BASE + "/last.json").items()}
    except Exception:
        return {}


def update_last(path):
    """Remember each place's most recent posted menu, so a day with nothing posted can reuse it."""
    last = {}
    if os.path.isfile(path):
        with open(path, encoding="utf-8-sig") as f:
            last = {int(k): v for k, v in json.load(f).items()}
    index = get(BASE + "/index.json")
    for date in sorted(index.get("dates", [])):
        for h in get(f"{BASE}/{date}.json").get("halls", []):
            meals = compact(h)
            hid = int(h["id"])
            if meals and (hid not in last or last[hid]["date"] <= date):
                last[hid] = {"date": date, "meals": meals}
    with open(path, "w", encoding="utf-8") as f:
        json.dump({str(k): v for k, v in sorted(last.items())}, f, ensure_ascii=False, separators=(",", ":"))
    print(json.dumps({"last": {str(k): v["date"] for k, v in sorted(last.items())}}))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="db-upload")
    ap.add_argument("--update-last", metavar="PATH", help="only refresh the last-posted-menu file and exit")
    a = ap.parse_args()
    if a.update_last:
        update_last(a.update_last)
        return
    out = os.path.abspath(a.out)
    shutil.rmtree(out, ignore_errors=True)
    os.makedirs(out)
    manifest = []

    def write(doc_id, body, **meta):
        text = json.dumps(body, ensure_ascii=False, separators=(",", ":"))
        path = os.path.join(out, doc_id + ".json")
        with open(path, "w", encoding="utf-8") as f:
            f.write(text)
        manifest.append({"doc_id": doc_id, "file": path, **meta, "kb": round(len(text.encode()) / 1024, 1)})

    index = get(BASE + "/index.json")
    # The last menu each place posted. A day where a place posts nothing reuses it (marked carriedFrom),
    # so the app still has food to show and log; whether it's open still comes from its hours.
    last = load_last()
    for date in sorted(index.get("dates", [])):
        day = get(f"{BASE}/{date}.json")
        posted = set()
        for h in day.get("halls", []):
            meals = compact(h)
            if not meals:
                continue
            hid = int(h["id"])
            posted.add(hid)
            if hid not in last or last[hid]["date"] <= date:
                last[hid] = {"date": date, "meals": meals}
            write(f"{date}__{hid}", {"date": date, "hallId": hid, "hall": SHORT.get(hid), "scrapedAt": day.get("scrapedAt"),
                                     "meals": meals}, date=date, hallId=hid, items=sum(len(m["items"]) for m in meals))
        for hid in SHORT:
            src = last.get(hid)
            if hid in posted or not src or src["date"] >= date:
                continue
            write(f"{date}__{hid}", {"date": date, "hallId": hid, "hall": SHORT.get(hid), "carriedFrom": src["date"],
                                     "meals": src["meals"]}, date=date, hallId=hid,
                  items=sum(len(m["items"]) for m in src["meals"]))
    try:
        hours = get(BASE.rsplit("/menus", 1)[0] + "/hours.json")
        write("hours", hours, date="", hallId=0, items=len(hours.get("units", [])))
    except Exception as e:  # menus still load if hours are missing
        print(json.dumps({"warning": f"no hours file: {e}"}))
    print(json.dumps({"updated": index.get("updated"), "manifest": manifest}))


if __name__ == "__main__":
    main()
