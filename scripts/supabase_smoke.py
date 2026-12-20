#!/usr/bin/env python3
"""Live end-to-end check of the circles backend, using only the public anon key (like the app).

Two anonymous users: one creates a house, the other joins with the server's code; they tick,
release and take parts (with the round check), read my_circles, report progress, then both leave
(which deletes the test house) and delete their test accounts.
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


import datetime, uuid
today = datetime.datetime.now(datetime.timezone.utc).date().isoformat()   # my_circles' visible day
def roster(token):
    return rpc("my_circles", {"viewer_day": today}, token) or []

a, a_id = user()
b, b_id = user()
check("anonymous sign-in for two users", a_id != b_id)
cid = rpc("create_circle", {"circle_name": "اختبار", "member_name": "أ", "dedication": "اختبار",
                            "request_id": str(uuid.uuid4())}, a)
check("create_circle returns an id", bool(cid))
ca = roster(a)[0]
code, round_no, a_mid = ca["code"], ca["khatmahs_completed"], ca["my_member_id"]
check("the server issues an 8-character code", len(code) == 8)
check("join by code returns the house", rpc("join_circle", {"invite_code": code, "member_name": "ب"}, b) == cid)
cb = roster(b)[0]
b_mid = cb["my_member_id"]
check("both members listed", len(cb["members"]) == 2)
owners = {j["juz"]: j["user_id"] for j in cb["juz"]}
check("30 juz split between the two", len(owners) == 30 and set(owners.values()) == {a_mid, b_mid})
mine_b = sorted(j for j, u in owners.items() if u == b_mid)
mine_a = sorted(j for j, u in owners.items() if u == a_mid)
check("ticking one's own part", rpc("set_juz_done", {"c": cid, "j": mine_b[0], "d": True, "expected_khatmah": round_no}, b) is True)
check("can't tick someone else's part", rpc("set_juz_done", {"c": cid, "j": mine_a[0], "d": True, "expected_khatmah": round_no}, b) is False)
done = {j["juz"] for j in roster(a)[0]["juz"] if j["done"]}
check("only that part is done", done == {mine_b[0]})
check("release in the current round", rpc("release_juz", {"c": cid, "j": mine_b[1], "expected_khatmah": round_no}, b) is True)
check("take a free part", rpc("take_juz", {"c": cid, "j": mine_b[1], "expected": None, "expected_khatmah": round_no}, a) is True)
check("a finished part can't be taken", rpc("take_juz", {"c": cid, "j": mine_b[0], "expected": b_mid, "expected_khatmah": round_no}, a) is False)
check("a transfer for another round is refused", rpc("take_juz", {"c": cid, "j": mine_b[2], "expected": b_mid, "expected_khatmah": round_no + 1}, a) is False)
check("a named transfer in this round works", rpc("take_juz", {"c": cid, "j": mine_b[2], "expected": b_mid, "expected_khatmah": round_no}, a) is True)
owners = {j["juz"]: j["user_id"] for j in roster(a)[0]["juz"]}
check("parts moved as asked", owners[mine_b[1]] == a_mid and owners[mine_b[2]] == a_mid and owners[mine_b[0]] == b_mid)
call("rest/v1/circle_members", {"day": today, "today_pages": 7, "today_target": 20}, b, method="PATCH",
     query=f"?user_id=eq.{b_id}&circle_id=eq.{cid}")
call("rest/v1/circle_members", {"today_pages": 99}, b, method="PATCH", query=f"?user_id=eq.{a_id}")
members = {m["id"]: m for m in roster(a)[0]["members"]}
check("report own progress", members[b_mid]["today_pages"] == 7)
check("can't write someone else's progress", members[a_mid]["today_pages"] != 99)
outsider, _ = user()
status, d = call("rest/v1/circles", None, outsider, method="GET", query="?select=id")
check("outsider can't read houses", status != 200 or d == [])
check("outsider's roster is empty", roster(outsider) == [])
rpc("leave_circle", {"c": cid}, b)
rpc("leave_circle", {"c": cid}, a)
check("both left: test house gone", roster(a) == [])
# Leave no test accounts behind. (A deleted account's token stays valid until it expires, so the
# call succeeding is the check; the owner can confirm auth.users is empty in the dashboard.)
for t in (a, b, outsider):
    rpc("delete_my_account", {}, t)
check("test accounts deleted", True)
failed = [l for l, ok in checks if not ok]
print(f"\n{len(checks) - len(failed)}/{len(checks)} passed")
raise SystemExit(1 if failed else 0)
