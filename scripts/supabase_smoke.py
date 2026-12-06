#!/usr/bin/env python3
"""Live end-to-end check of the circles backend, using only the public anon key (like the app).

Two anonymous users: one creates a circle, the other joins with the code; they tick, take and
release juz, read my_circles, report progress, then both leave (which deletes the test circle).
Run: python3 -I scripts/supabase_smoke.py
"""
import json, os, re, random, string, urllib.request, urllib.error

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
cfg = open(os.path.join(ROOT, "App", "Model", "AppSettings.swift"), encoding="utf-8").read()
URL = re.search(r'supabaseURL = "([^"]+)"', cfg).group(1)
ANON = re.search(r'supabaseAnonKey = "([^"]+)"', cfg).group(1)


def call(path, body=None, token=None, method="POST", query=""):
    req = urllib.request.Request(f"{URL}/{path}{query}", method=method,
                                 data=None if body is None else json.dumps(body).encode())
    req.add_header("apikey", ANON)
    req.add_header("Content-Type", "application/json")
    req.add_header("Authorization", f"Bearer {token or ANON}")
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            raw = r.read().decode()
            return r.status, (json.loads(raw) if raw.strip() else None)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]


def user():
    status, d = call("auth/v1/signup", {"data": {}})
    assert status == 200, (status, d)
    return d["access_token"], d["user"]["id"]


def rpc(name, args, token):
    status, d = call(f"rest/v1/rpc/{name}", args, token)
    assert status in (200, 204), (name, status, d)
    return d


checks = []
def check(label, ok):
    checks.append((label, ok))
    print(("PASS " if ok else "FAIL ") + label)


a, a_id = user()
b, b_id = user()
check("anonymous sign-in for two users", a_id != b_id)
code = "".join(random.choice("ABCDEFGHJKMNPQRSTUVWXYZ23456789") for _ in range(6))  # same alphabet as KhatmahSplit.makeCode
cid = rpc("create_circle", {"circle_name": "اختبار", "member_name": "أ", "invite_code": code,
                            "max_members": 5, "dedication": "اختبار"}, a)
check("create_circle returns an id", bool(cid))
rpc("join_circle", {"invite_code": code.lower(), "member_name": "ب"}, b)
circles = rpc("my_circles", {}, b)
c = circles[0]
check("join by code (any case) shows both members", len(c["members"]) == 2)
owners = {j["juz"]: j["user_id"] for j in c["juz"]}
check("30 juz split between the two", len(owners) == 30 and set(owners.values()) == {a_id, b_id})
mine_b = sorted(j for j, u in owners.items() if u == b_id)
mine_a = sorted(j for j, u in owners.items() if u == a_id)
rpc("toggle_juz", {"c": cid, "j": mine_b[0]}, b)
rpc("toggle_juz", {"c": cid, "j": mine_a[0]}, b)  # not b's: no-op
done = {j["juz"] for j in rpc("my_circles", {}, a)[0]["juz"] if j["done"]}
check("toggle own juz only", done == {mine_b[0]})
rpc("release_juz", {"c": cid, "j": mine_b[1]}, b)
rpc("take_juz", {"c": cid, "j": mine_b[1]}, a)
rpc("take_juz", {"c": cid, "j": mine_b[0]}, a)  # done: can't be taken
owners = {j["juz"]: j["user_id"] for j in rpc("my_circles", {}, a)[0]["juz"]}
check("release then take moves the juz", owners[mine_b[1]] == a_id)
check("a finished juz can't be taken", owners[mine_b[0]] == b_id)
status, _ = call("rest/v1/circle_members", {"today_pages": 7, "today_target": 20, "streak": 3, "day": "2027-02-19"},
                 b, method="PATCH", query=f"?user_id=eq.{b_id}")
status2, _ = call("rest/v1/circle_members", {"today_pages": 99}, b, method="PATCH", query=f"?user_id=eq.{a_id}")
members = {m["id"]: m for m in rpc("my_circles", {}, a)[0]["members"]}
check("report own progress", members[b_id]["today_pages"] == 7)
check("can't write someone else's progress", members[a_id]["today_pages"] != 99)
outsider, _ = user()
status, d = call("rest/v1/circles", None, outsider, method="GET", query="?select=id")
check("outsider sees no circles", status == 200 and d == [])
rpc("leave_circle", {"c": cid}, b)
rpc("leave_circle", {"c": cid}, a)
check("both left: test circle gone", rpc("my_circles", {}, a) in ([], None))
failed = [l for l, ok in checks if not ok]
print(f"\n{len(checks) - len(failed)}/{len(checks)} passed")
raise SystemExit(1 if failed else 0)
