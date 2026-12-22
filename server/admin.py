"""Operator tool for the machine that runs the server.

python admin.py --db afterhours.sqlite3 reports
python admin.py --db afterhours.sqlite3 ban <player id>      (takes effect within 5 seconds)
python admin.py --db afterhours.sqlite3 unban <player id>
python admin.py --db afterhours.sqlite3 backup <new file>    (safe while the server runs)
"""

import argparse
import os
import sqlite3
import sys
from pathlib import Path


def main(arguments=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--db", default=os.environ.get("AFTERHOURS_DB", "afterhours.sqlite3"))
    parser.add_argument("action", choices=["reports", "ban", "unban", "backup"])
    parser.add_argument("value", nargs="?", default="")
    args = parser.parse_args(arguments)
    if not Path(args.db).is_file():
        sys.exit(f"No database at {args.db}")
    db = sqlite3.connect(args.db, timeout=5)
    try:
        if args.action == "reports":
            for row in db.execute("""SELECT target,p.name,count(*),count(DISTINCT reporter),group_concat(DISTINCT reason),
                    max(created),p.banned FROM reports JOIN profiles p ON p.uid=target
                    GROUP BY target ORDER BY count(DISTINCT reporter) DESC, max(created) DESC LIMIT 100"""):
                print("%s  %-20s %d reports by %d players  [%s]  last %s%s" % (*row[:6], "  BANNED" if row[6] else ""))
        elif args.action == "backup":
            if not args.value or Path(args.value).exists():
                sys.exit("Name a new file for the backup")
            target = sqlite3.connect(args.value)
            with target:
                db.backup(target)
            ok = target.execute("PRAGMA integrity_check").fetchone()[0]
            target.close()
            print(f"Backup {args.value}: {ok}")
        else:
            with db:
                changed = db.execute("UPDATE profiles SET banned=? WHERE uid=?",
                                     (int(args.action == "ban"), args.value)).rowcount
            if not changed:
                sys.exit("No such player")
            print(f"{args.action}: {args.value}")
    finally:
        db.close()


if __name__ == "__main__":
    main()
