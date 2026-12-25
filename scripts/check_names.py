#!/usr/bin/env python3
"""Compiles the app on Linux as far as its mistakes go, so that a name, label, member or type the compiler would refuse is
found in seconds and not after a build of 25 minutes on a Mac.

SwiftUI and Apple's other frameworks don't exist here, but Swift's own compiler does. So scripts/apple declares what the
app uses of them, as Apple's documentation does, and the compiler checks every target against that: the app, the widgets,
the lock's extensions and the robot finger's tests, with every set of `#if` conditions they are built with. Needs Docker.
Run it before pushing:

    python3 -I scripts/check_names.py

Something of Apple's the app didn't use before isn't known here: the line says so, and its declaration goes into
scripts/apple. What is declared wrongly there is judged wrongly here, so the Mac has the last word.
"""
import collections
import glob
import hashlib
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.dirname(HERE)        # or another checkout of the app
CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "khatmat-tools", "names")
IMAGE = "swift:6.2-noble"
SWIFT = ("swiftc -frontend -swift-version 5 -enable-objc-interop -diagnostic-style llvm "
         "-plugin-path /usr/lib/swift/host/plugins -module-cache-path /c-modules")

# The sets of conditions each target is built with, from project.yml, scripts/ci-phone.sh and project.lock.yml. The first
# is checked whole; of the others, what an `#if` can change. IPHONE and SIMULATOR stand for what Swift itself asks there.
APP = [("DEBUG", "LOCK", "SIMULATOR"), (), ("TEST_COPY", "LOCK")]
LOCKED = [("LOCK", "LOCK_ENTITLED"), ("DEBUG", "LOCK", "LOCK_ENTITLED", "SIMULATOR")]
BUILDS = {"KhatmatAlBait": APP + LOCKED, "WirdWidgets": APP, "GestureTests": APP[:1]}        # the lock's extensions: LOCKED
# What a target sees without an import: an iPhone's Foundation has more than Linux's, and its XCTest has the robot finger.
UNASKED = {"GestureTests": ("FoundationOnApple", "XCUIAutomation")}
# Said in the app and in scripts/apple of what only a newer iPhone has.
NEEDS = re.compile(r"@available\(iOS (\d+)[\d.]*, \*\)")
# Compiling for Objective-C, which `@objc` and `#selector` need, Linux's Swift can't pass `&x` as a pointer.
NOT_OURS = "broken standard library: cannot find intrinsic operations on Unsafe"
TOO_LONG = "unable to type-check this expression in reasonable time"


def read(*path):
    with open(os.path.join(ROOT, *path), encoding="utf-8") as f:
        return f.read()


def targets():
    """Each target's files: as the Xcode project lists them, and the lock's extensions as project.lock.yml does."""
    where = collections.defaultdict(list)
    for folder in ("App", "Shared", "Widgets", "Extensions", "Tests"):
        for f in sorted(glob.glob(os.path.join(ROOT, folder, "**", "*.swift"), recursive=True)):
            where[os.path.basename(f)].append(os.path.relpath(f, ROOT))
    project = read("KhatmatAlBait.xcodeproj", "project.pbxproj")
    phases = {key: re.findall(r"/\* (\S+\.swift) in Sources \*/", body) for key, body in
              re.findall(r"(\w{24}) /\* Sources \*/ = \{(.*?)\n\t\t\};", project, re.S)}
    found = {}
    for phase, name in re.findall(r"isa = PBXNativeTarget;.*?(\w{24}) /\* Sources \*/.*?\n\t\t\tname = (\w+);", project, re.S):
        found[name] = [f for file in phases[phase] for f in where[file]]
        for file in phases[phase]:
            if len(where[file]) > 1:
                sys.exit(f"{' and '.join(where[file])}: the project's list tells files apart by name only, so give one another name")
    if os.path.exists(os.path.join(ROOT, "project.lock.yml")):
        for name, sources in re.findall(r"^  (\w+):\n    type: app-extension\n.*?sources:\n((?:      - path: [^\n]*\n)+)",
                                        read("project.lock.yml"), re.M | re.S):
            folders = tuple(path + "/" for path in re.findall(r"path: (\S+)", sources))
            found[name] = [f for files in where.values() for f in files if f.startswith(folders)]
    return found


def plain(text):
    """The code with what Linux's compiler would take otherwise put in its words, line for line: modules made here have no
    parts, and `#if` asks about the iPhone. Which iOS something needs (NEEDS) it can't judge, but it does say where
    something deprecated is used; the rest is `reached`."""
    text = NEEDS.sub(r'@available(*, deprecated, message: "iOS \1")', text)
    text = re.sub(r"^(\s*(?:@\w+ )?import \w+)\.\w+", r"\1", text, flags=re.M)
    return re.sub(r"^\s*#(?:if|elseif).*", lambda line: line.group(0).replace("os(iOS)", "IPHONE")
                  .replace("targetEnvironment(simulator)", "SIMULATOR"), text, flags=re.M)


def active(text, conditions):
    """The lines that are compiled with these conditions."""
    lines, ifs = [], []        # ifs: (this branch is on, one of them has been)
    for line in text.split("\n"):
        mark = re.match(r"\s*#(if|elseif|else|endif)\b(.*)", line)
        if not mark:
            if all(on for on, _ in ifs):
                lines.append(line)
            continue
        word, asked = mark.group(1), re.sub(r"\w+(\([^)]*\))?", lambda m: str(bool(m.group(1)) or m.group(0) in conditions),
                                            mark.group(2).split("//")[0])
        holds = word == "else" or word != "endif" and eval(asked.replace("||", " or ").replace("&&", " and ").replace("!", " not "))
        if word == "if":
            ifs.append((holds, holds))
        elif word == "endif":
            ifs.pop()
        else:
            been = ifs.pop()[1]
            ifs.append((holds and not been, holds or been))
    return lines


def declared(lines):
    """What the types and extensions in these lines declare: (name, how, in which type). Not what is inside functions."""
    found, scopes = set(), []
    for line in lines:
        bare = re.sub(r'"(?:\\.|[^"\\])*"', '""', line).split("//")[0]
        kind = re.search(r"\b(?:struct|class|enum|protocol|actor|extension) (\w+)(.*)", bare)
        private = re.search(r"\bprivate (?!\(set)", bare)        # its file is looked at anyway
        if all(scopes) and not private:
            owner = scopes[-1] if scopes else ""
            how = re.sub(r"\b(true|false)\b", "true", bare).strip()
            found.update((n, how, owner) for n in re.findall(r"\b(?:func|var|let|typealias) (\w+)", bare) if n != "body")
            found.update((n, how, owner) for cases in re.findall(r"\bcase (\w.*)", bare) for n in re.findall(r"\w+", cases))
            if kind and ("extension" not in bare or ":" in kind.group(2)):
                found.add((kind.group(1), how, owner))
        for brace in re.findall(r"[{}]", bare):
            if brace == "{":
                scopes.append(kind.group(1) if kind and not private else "")
            elif scopes:
                scopes.pop()
    return found


def differing(one, other):
    """The names a file must use for its code to mean something else with other conditions."""
    changed, both = one ^ other, {(name, owner) for name, _, owner in one} & {(name, owner) for name, _, owner in other}
    made = {name for name, how, _ in one | other if re.search(r"\b(?:struct|class|enum|protocol|actor) " + name, how)}
    # A type that is there only on one side (a page of the lock) can be reached only through something that is on both.
    def named(owned):
        return {word for name, how, owner in changed if owned(name, owner) for word in re.findall(r"\w+", how)} & made
    reached = named(lambda name, owner: (name, owner) in both or owner not in made or (owner, "") in both)
    while more := named(lambda _, owner: owner in reached) - reached:
        reached |= more
    # Its static members need its name, which is among the names already. What the types that stand in for each other
    # (LockController, NoLock) say alike is no difference.
    alike = collections.Counter((name, how) for name, how, owner in changed if owner in reached)
    return {name for name, how, owner in changed if owner not in made or (owner, "") in both
            or owner in reached and alike[name, how] < 2 and "static " not in how}


def plan(files, texts):
    """What to check: (target, conditions, all its files, those to look at now)."""
    work = []
    for target, sources in files.items():
        first, *others = BUILDS.get(target, LOCKED)
        work.append((target, first, sources, sources))
        for conditions in others:
            both = {f: (active(texts[f], first), active(texts[f], conditions)) for f in sources if "#if" in texts[f]}
            touched = {f for f, (one, other) in both.items() if one != other}
            names = differing(*(set().union(*(declared(both[f][side]) for f in touched)) for side in (0, 1)))
            some = [f for f in sources if f in touched or names & texts[f].words]
            if some:
                work.append((target, conditions, sources, some))
    return work


class Text(str):
    """A file's code and, once asked for, the words in it."""
    @property
    def words(self):
        if not hasattr(self, "_words"):
            self._words = set(re.findall(r"\w+", re.sub(r"//.*", "", self)))
        return self._words


def declarations():
    """scripts/apple: each framework's text. An interface spells out what Swift makes for an enum with raw values; here that
    is done for all of them."""
    stubs = {}
    for f in sorted(glob.glob(os.path.join(HERE, "apple", "*.swiftinterface"))):
        with open(f, encoding="utf-8") as text:
            stubs[os.path.basename(f).split(".")[0]] = plain(re.sub(
                r"enum \w+: (U?Int\d*|String)\b[^{\n]*\{", lambda m: f"{m.group(0)} public init?(rawValue: {m.group(1)}) ; "
                f"public var rawValue: {m.group(1)} {{ get }} ; public typealias RawValue = {m.group(1)} ;", text.read()))
    return stubs


class Bench:
    """A folder with what one container needs: the code, the commands to run in it, and what they said."""

    def __init__(self, folder, texts):
        self.folder, self.commands, self.jobs = folder, ["cd /bench/src"], []
        for name, text in texts.items():
            self.put("src/" + name, text)

    def put(self, name, text):
        path = os.path.join(self.folder, name)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as f:
            f.write(text)

    def make_frameworks(self, stubs, swift):
        """Those that need no other first, side by side."""
        machine, done = os.uname().machine, set()
        needs = {m: set(re.findall(r"^(?:@_exported )?import (\w+)", text, re.M)) & set(stubs) for m, text in stubs.items()}
        while len(done) < len(stubs):
            ready = [m for m in stubs if m not in done and needs[m] <= done]
            if not ready:
                sys.exit("scripts/apple: these import each other: " + ", ".join(sorted(set(stubs) - done)))
            for m in ready:
                self.put(f"apple/{m}.swiftinterface", "// swift-interface-format-version: 1.0\n// swift-module-flags: -target "
                         f"{machine}-unknown-linux-gnu -enable-objc-interop -swift-version 5 -module-name {m}\n"
                         "import Swift; import _Concurrency; import _StringProcessing;" + stubs[m])
                self.commands.append(f"{swift} -compile-module-from-interface -module-name {m} ../apple/{m}.swiftinterface "
                                     f"-o ../apple/{m}.swiftmodule > ../apple/{m}.txt 2>&1 &")
            self.commands.append("wait; ! grep -q error: ../apple/*.txt || exit 0")        # nothing else would mean anything
            done |= set(ready)

    def make_core(self, files, swift):
        """WirdCore as the app sees it, only what is public; the inside of its functions is checked beside the app."""
        self.put("src/Bundle.swift", "import Foundation\nextension Bundle { static let module = Bundle.main }\n")        # SwiftPM's
        self.put("core.list", "\n".join([*files, "Bundle.swift"]))
        swift += " -parse-as-library -module-name WirdCore -filelist ../core.list"
        self.commands.append(f"mkdir -p ../core; {swift} -emit-module -experimental-skip-non-inlinable-function-bodies-without-types "
                             "-emit-module-path ../core/WirdCore.swiftmodule > ../core/WirdCore.txt 2>&1 || exit 0")
        self.jobs.append(("WirdCore", (), 300_000, f"{swift} -emit-sil -o /dev/null"))

    def check(self, target, conditions, sources, some, sizes, swift):
        """`-emit-sil` is as far as the compiler goes looking for mistakes: a missing return, a value used before it is set."""
        n = len(self.jobs)
        self.put(f"{target}.list", "\n".join(sources))
        self.put(f"{n}.now", "\n".join(some))
        self.put(f"{n}.none", "\n".join("/dev/null" for _ in some))
        flags = ["-D " + c for c in conditions] + ["-import-module " + m for m in UNASKED.get(target, ("FoundationOnApple",))]
        self.jobs.append((target, conditions, sum(sizes[f] for f in some),
                          f"{swift} {' '.join(flags)} -emit-sil -parse-as-library -module-name {target} -filelist ../{target}.list "
                          f"-primary-filelist ../{n}.now -output-filelist ../{n}.none"))

    def run(self, processors):
        """The longest jobs first. Gives (target, conditions, output) of each.

        One wrong name in a long view has the compiler try every way to read the whole of it, for a minute and more. So it
        looks first with a limit on that (in steps, the same on every computer). Where this finds nothing but views it
        calls too long, and nothing is wrong elsewhere either, it looks again with Swift's own limit, and that counts."""
        for n, (*_, command) in enumerate(self.jobs):
            self.put(f"jobs/{n}", f"""{command} -solver-scope-threshold=10000 > ../{n}.out 2>&1 && exit
code=$?
if grep error: ../{n}.out | grep -q '{TOO_LONG}'; then
  if cat ../*.out | grep error: | grep -qvE '{TOO_LONG}|{NOT_OURS}'; then echo "cut short" >> ../{n}.out
  else {command} > ../{n}.out 2>&1 && exit; code=$?; fi
fi
echo "stopped with code $code" >> ../{n}.out
""")
        order = sorted(range(len(self.jobs)), key=lambda n: -self.jobs[n][2])
        self.commands.append(f"printf '%s\\n' {' '.join(map(str, order))} | xargs -P {processors} -I N bash ../jobs/N")
        self.put("all.sh", "\n".join(self.commands))
        os.makedirs(os.path.join(CACHE, "c-modules"), exist_ok=True)        # Swift's own; making them takes a second and a half
        name = "check-names-" + os.path.basename(self.folder)
        signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))
        try:
            done = subprocess.run(["docker", "run", "--rm", "--name", name, "--network", "none", "-u", f"{os.getuid()}:{os.getgid()}",
                                   "-e", "HOME=/tmp", "-v", f"{self.folder}:/bench", "-v", f"{CACHE}:/cache:ro",
                                   "-v", f"{CACHE}/c-modules:/c-modules", IMAGE, "nice", "timeout", "600", "bash", "/bench/all.sh"])
        except BaseException:        # stopped by hand: the container would go on by itself
            subprocess.run(["docker", "kill", name], capture_output=True)
            raise
        if done.returncode:
            sys.exit("check_names.py: the compiler's container stopped (see above), so nothing was checked")
        said = []
        for n, (target, conditions, *_) in enumerate(self.jobs):
            out = os.path.join(self.folder, f"{n}.out")
            if os.path.exists(out):
                with open(out, encoding="utf-8", errors="replace") as text:
                    said.append((target, conditions, text.read()))
        return said

    def made(self, folder):
        """What went wrong making the modules in this folder."""
        said = ""
        for f in sorted(glob.glob(os.path.join(self.folder, folder, "*.txt"))):
            with open(f, encoding="utf-8") as text:
                said += text.read()
        return said


def compiled(work, texts, core):
    """Everything the compiler said of this work: (target, conditions, output). What didn't change since is kept."""
    try:
        image = subprocess.run(["docker", "image", "inspect", "-f", "{{.Id}}", IMAGE], capture_output=True, text=True).stdout
    except FileNotFoundError:
        sys.exit("check_names.py needs Docker")
    stubs, processors = declarations(), len(os.sched_getaffinity(0))
    key = hashlib.sha256("\0".join([image, SWIFT, os.uname().machine, *stubs, *stubs.values()]).encode())
    apple = "apple-" + key.hexdigest()[:20]
    key.update("\0".join([*core, *core.values()]).encode())
    kept = {"apple": apple, "core": "core-" + key.hexdigest()[:20]}
    new = [folder for folder, name in kept.items() if not os.path.isdir(os.path.join(CACHE, name))]
    for folder in kept.keys() - new:
        os.utime(os.path.join(CACHE, kept[folder]))        # in use: the eight used last are kept
    swift = SWIFT + "".join(f" -I /bench/{folder}" if folder in new else f" -I /cache/{name}" for folder, name in kept.items())
    os.makedirs(CACHE, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=CACHE, prefix="run-") as folder:
        bench = Bench(folder, {**texts, **core})
        if "apple" in new:
            bench.make_frameworks(stubs, swift)
        if "core" in new:
            bench.make_core(list(core), swift)
        sizes = {f: len(text) for f, text in texts.items()}
        share = sum(sizes[f] for *_, some in work for f in some) / (2 * processors)
        for target, conditions, sources, some in work:
            parts = [[] for _ in range(max(1, round(sum(sizes[f] for f in some) / share)))]
            for f in sorted(some, key=sizes.get, reverse=True):
                min(parts, key=lambda part: sum(sizes[x] for x in part)).append(f)
            for part in parts:
                bench.check(target, conditions, sources, part, sizes, swift)
        said = bench.run(processors)
        jobs = len(said) == len(bench.jobs)
        for folder in new:
            wrong = bench.made(folder)
            if "error:" in wrong:
                return [(folder, (), wrong)]
            if folder == "apple" or "error:" not in "".join(out for target, _, out in said if target == "WirdCore"):
                try:
                    os.rename(os.path.join(bench.folder, folder), os.path.join(CACHE, kept[folder]))
                except OSError:
                    pass        # another run was first
    if not jobs:
        sys.exit("check_names.py: the modules couldn't be made and nothing said why, so nothing was checked")
    for old in glob.glob(os.path.join(CACHE, "run-*")):        # left by a run that was killed
        if time.time() - os.path.getmtime(old) > 3600:
            shutil.rmtree(old, ignore_errors=True)
    for kind in kept:
        for old in sorted(glob.glob(os.path.join(CACHE, kind + "-*")), key=os.path.getmtime)[:-8]:
            shutil.rmtree(old, ignore_errors=True)
    return said


def reached(text, line, column, version):
    """Whether this place is only reached on an iPhone with that iOS: inside `if #available`, after `guard #available`."""
    *above, here = text.split("\n")[:line]
    before = "\n".join([*above, here.encode()[:column - 1].decode()])        # Swift counts a line in bytes: Arabic takes two
    before = re.sub(r'"(?:\\.|[^"\\\n])*"|//[^\n]*', "", before)
    blocks, start, was = [""], 0, ""        # each open block: only for "newer" ones, "older" ones, a "guard"'s way out
    for brace in re.finditer(r"[{}]", before):
        head, start = before[start:brace.start()], brace.end()
        if brace.group() == "}":
            was = blocks.pop() if len(blocks) > 1 else ""
            if was == "guard":
                blocks[-1] = "newer"
            continue
        asks = [un for un, asked in re.findall(r"#(un)?available\(iOS (\d+)", head) if int(asked) >= version]
        if asks:
            blocks.append("guard" if re.search(r"\bguard\b[^\n]*#available", head) else "older" if asks[0] else "newer")
        else:
            blocks.append("newer" if head.strip() == "else" and was == "older" else "")
    return "newer" in blocks


def problems(said, texts):
    """One line for each thing the compiler refuses, and where, if not in the app's own Debug build."""
    code = "\n".join(texts.values())
    known = set(re.findall(r"\b(?:func|var|let|case|struct|class|enum|protocol|typealias|actor) `?(\w+)", code))
    types = set(re.findall(r"\b(?:struct|class|enum|protocol|typealias|actor) (\w+)", code))
    home = {name: m for m, text in declarations().items() for name in re.findall(r"\b(?:struct|class|enum|protocol) (\w+)", text)}
    oldest = int(re.search(r'iOS: "(\d+)', read("project.yml")).group(1))        # the oldest iPhone the app runs on
    found = collections.defaultdict(set)
    for target, conditions, out in said:
        errors = re.findall(r"^([^\s:]+\.swift(?:interface)?|<unknown>):(\d+)(?::\d+)?: error: (.*)", out, re.M)
        if target == "apple":        # two lines were put before its own; and one that fails takes those that import it along
            errors = [("scripts/" + file.removeprefix("../"), int(line) - 2, what) for file, line, what in errors
                      if not re.search("failed to build module|no such module", what)] or [("scripts/apple", 0, out)]
        for file, line, column, name, version in re.findall(
                r"^([^\s:]+\.swift):(\d+):(\d+): warning: (.*?) (?:is|was) deprecated(?: in .*?)?: iOS (\d+)", out, re.M):
            if file in texts and int(version) > oldest and not reached(texts[file], int(line), int(column), int(version)):
                errors.append((file, line, f"{name} needs iOS {version}: only inside `if #available(iOS {version}.0, *)`"))
        if not errors and "stopped with code" in out:
            errors = [(target, 0, "the compiler gave up: " + out[-600:].strip())]
        for file, line, what in errors:
            if not (what.startswith(NOT_OURS) or TOO_LONG in what and "\ncut short" in out):
                found[file, int(line), re.sub(r" \[#\w+\]$", "", what).strip()].add((target, conditions))
    # What a macro wrote (@Observable) goes wrong because of a line of ours, which has its own error.
    ours = {at: where for at, where in found.items() if "@__swiftmacro" not in at[0]} or found
    # After a name that isn't known, what the compiler then can't work out in that file says nothing more.
    unknown = {file for file, _, what in ours if re.match("cannot find|.*has no member|no such module", what)}
    return [f"{file}:{line}: {what}{place(where)}" +
            ("" if file.startswith(("Packages", "scripts")) else advice(what, known, types, home))
            for (file, line, what), where in sorted(ours.items())
            if file not in unknown or not re.search("contextual (base|type)|could not be inferred", what)]


def place(where):
    target, conditions = min(where)
    if ("KhatmatAlBait", APP[0]) in where or target in ("GestureTests", "WirdCore", "apple", "core"):
        return ""
    usual = BUILDS.get(target, LOCKED)[0]
    if conditions == usual:
        return f" (in {target})"
    with_, without = (" ".join(c for c in some if c != "SIMULATOR") for some in (conditions, usual))
    return f" (in {target}, built " + (f"with {with_})" if with_ else f"without {without})")


def advice(what, known, types, home):
    """Where a name goes that nothing here knows: it may be new of Apple's."""
    unknown = re.search(r"(?:cannot find(?: type)?|has no(?: dynamic)? member|no such module) '(\w+)", what)
    if not unknown or unknown.group(1) in known:
        return ""
    if "no such module" in what:
        return f"; if it is Apple's, start scripts/apple/{unknown.group(1)}.swiftinterface"
    owner = re.search(r"type '(?:any |some )?(\w+).* has no", what)
    if not owner:
        return "; if it is Apple's, declare it in scripts/apple (SwiftUI.swiftinterface, or its own framework's)"
    if owner.group(1) in types:
        return ""
    file = f"/{home[owner.group(1)]}.swiftinterface" if owner.group(1) in home else ""
    return f"; if Apple has it, declare it in scripts/apple{file}"


def main():
    files = targets()
    texts = {f: Text(plain(read(f))) for sources in files.values() for f in sources}
    work = plan(files, texts)
    core = {os.path.relpath(f, ROOT): read(f) for f in
            sorted(glob.glob(os.path.join(ROOT, "Packages", "WirdCore", "Sources", "**", "*.swift"), recursive=True))}
    bad = problems(compiled(work, texts, core), {**texts, **core})
    print("\n".join(bad) if bad else f"every name, label and type holds ({len(texts)} files, {len(work)} builds)")
    sys.exit(bool(bad))


if __name__ == "__main__":
    main()
