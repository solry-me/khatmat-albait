#!/usr/bin/env python3
"""Creates the circles backend on a fresh Supabase project, on the FREE plan only.

The token comes from the environment, never from arguments:
  box keys run supabase -- python3 -I scripts/supabase_new_project.py            # check only
  box keys run supabase -- python3 -I scripts/supabase_new_project.py --create --pass-file F

Without --create it only reports the organisation and its plan. With --create it:
 1. refuses unless the organisation is on the free plan (nothing may cost money);
 2. creates project "khatmat-albait" in Frankfurt with a random database password, written to
    --pass-file (mode 600) for `box keys add supabase-db --file F`;
 3. waits until it is healthy, runs supabase/schema.sql, and sets the sign-ins (AUTH, below);
 4. prints the project URL and the public anon key for Config in App/Model/AppSettings.swift.
"""
import json, os, secrets, string, sys, time, urllib.error, urllib.request

API = "https://api.supabase.com/v1"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOKEN = os.environ.get("SUPABASE_ACCESS_TOKEN", "")
NAME, REGION = "khatmat-albait", "eu-central-1"
# All free on every plan (Authentication → Rate Limits, and Sessions, in the dashboard). Supabase counts sign-ins and
# refreshes by address, and a mobile carrier puts many phones behind one, all reminded at the same Maghrib.
AUTH = {
    "external_anonymous_users_enabled": True,
    "rate_limit_anonymous_users": 300,   # an hour, by address; 30 was one family gathering
    "rate_limit_token_refresh": 3000,    # five minutes, by address; 150 is one every two seconds
    "jwt_exp": 86400,                    # a day: one refresh a day for each phone, not one at each opening
}
# The audit log must not be kept in the database ("audit_log_disable_postgres": true, as projects made since late 2025
# have it, or Authentication → Audit Logs in the dashboard): each refresh leaves two rows there that nothing removes, in
# a database that may hold 500 MB.


def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method,
                                 data=None if body is None else json.dumps(body).encode())
    req.add_header("Authorization", "Bearer " + TOKEN)
    req.add_header("Content-Type", "application/json")
    req.add_header("User-Agent", "khatmat-setup")
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read().decode()
            return r.status, (json.loads(raw) if raw.strip() else None)
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:400]


def die(msg):
    print("STOP: " + msg)
    sys.exit(1)


def main():
    if not TOKEN:
        die("no SUPABASE_ACCESS_TOKEN (run through `box keys run supabase --`)")
    create = "--create" in sys.argv
    status, orgs = call("GET", "/organizations")
    if status != 200:
        die(f"token rejected ({status})")
    if len(orgs) != 1:
        die(f"{len(orgs)} organisations; pick one by hand")
    org = orgs[0]
    status, detail = call("GET", f"/organizations/{org['slug'] if 'slug' in org else org['id']}")
    plan = (detail or {}).get("plan") if status == 200 else None
    status, projects = call("GET", "/projects")
    names = [p.get("name") for p in projects] if status == 200 else []
    print(f"organisation: plan={plan} projects={names}")
    if not create:
        return
    if plan != "free":
        die(f"plan is {plan!r}, not free: creating a project could cost money")
    if NAME in names:
        die(f"a project named {NAME} already exists")
    if "--pass-file" not in sys.argv:
        die("--pass-file PATH is required")
    pass_file = sys.argv[sys.argv.index("--pass-file") + 1]
    alphabet = string.ascii_letters + string.digits
    db_pass = "".join(secrets.choice(alphabet) for _ in range(32))
    fd = os.open(pass_file, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        f.write(db_pass)
    status, project = call("POST", "/projects", {"name": NAME, "organization_id": org["id"],
                                                  "region": REGION, "db_pass": db_pass})
    if status not in (200, 201):
        die(f"create failed ({status}): {project}")
    ref = project["id"]
    print(f"created {ref}; waiting for it to come up")
    for _ in range(90):
        status, p = call("GET", f"/projects/{ref}")
        if status == 200 and p.get("status") == "ACTIVE_HEALTHY":
            break
        time.sleep(10)
    else:
        die("not healthy after 15 minutes; rerun the remaining steps by hand")
    with open(os.path.join(ROOT, "supabase", "schema.sql"), encoding="utf-8") as f:
        schema = f.read()
    status, out = call("POST", f"/projects/{ref}/database/query", {"query": schema})
    if status not in (200, 201):
        die(f"schema failed ({status}): {out}")
    status, out = call("PATCH", f"/projects/{ref}/config/auth", AUTH)
    if status != 200:
        die(f"sign-in settings failed ({status}): {out}")
    status, keys = call("GET", f"/projects/{ref}/api-keys")
    anon = next((k["api_key"] for k in keys if k.get("name") == "anon"), None) if status == 200 else None
    print(f"url: https://{ref}.supabase.co")
    print(f"anon: {anon}")


if __name__ == "__main__":
    main()
