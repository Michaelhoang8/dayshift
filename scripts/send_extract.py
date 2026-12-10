"""Post nightshift collections extracts to the org, oldest first.

usage: python scripts/send_extract.py ORG_ALIAS [--every N] EXTRACT [EXTRACT ...]

--every N keeps only loans whose number is a multiple of N. A Developer
Edition org holds 5 MB of data, so the demo org gets every fourth loan.

Each file goes to POST /services/apexrest/nightshift/extract, the same call
the batch's file transfer would make after STEP060. The Salesforce CLI makes
the call (sf api request rest), so log in with the CLI first.
"""
import json
import os
import subprocess
import sys
import tempfile


def main():
    alias, args = sys.argv[1], sys.argv[2:]
    every = 1
    if args[:1] == ["--every"]:
        every, args = int(args[1]), args[2:]
    for path in args:
        if every > 1:
            lines = open(path).read().splitlines()
            keep = [lines[0]] + [l for l in lines[1:] if l and int(l[2:10]) % every == 0]
            fd, sample = tempfile.mkstemp(suffix=".csv")
            with os.fdopen(fd, "w") as f:
                f.write("\n".join(keep) + "\n")
            path = sample
        p = subprocess.run(["sf", "api", "request", "rest", "/services/apexrest/nightshift/extract",
                            "--method", "POST", "--header", "Content-Type:text/csv", "--body", "@" + path,
                            "--target-org", alias], capture_output=True, text=True)
        r = json.loads(p.stdout) if p.stdout.strip().startswith("{") else None
        if r:
            print(f"{r['businessDate']}  received {r['received']:>5}  new {r['loansCreated']:>4}  "
                  f"updated {r['loansUpdated']:>5}  cured {r['cured']:>4}  rejected {len(r['rejected'])}")
        else:
            print(f"{path}: {(p.stdout or p.stderr)[:400]}")
            sys.exit(1)


if __name__ == "__main__":
    main()
