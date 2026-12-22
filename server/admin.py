"""Operator tool for the machine that runs the server.

python admin.py --db afterhours.sqlite3 reports
python admin.py --db afterhours.sqlite3 ban <player id>      (takes effect within 5 seconds)
python admin.py --db afterhours.sqlite3 unban <player id>
python admin.py --db afterhours.sqlite3 erase <player id>    (a banned player asks for deletion; ban first)
python admin.py --db afterhours.sqlite3 backup <new file>    (safe while the server runs)
"""

import argparse
import os
import sqlite3
import sys
from pathlib import Path

from economy import Economy
from store import Store


def main(arguments=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--db", default=os.environ.get("AFTERHOURS_DB", "afterhours.sqlite3"))
    parser.add_argument("action", choices=["reports", "ban", "unban", "erase", "backup"])
    parser.add_argument("value", nargs="?", default="")
    args = parser.parse_args(arguments)
    if not Path(args.db).is_file():
        sys.exit(f"No database at {args.db}")
    db = sqlite3.connect(args.db, timeout=5)
    try:
        if args.action == "reports":
            for row in db.execute("""SELECT target,coalesce(p.name,'(deleted account)'),count(*),count(DISTINCT reporter),group_concat(DISTINCT reason),
                    max(created),p.banned,max(expires) FROM reports LEFT JOIN profiles p ON p.uid=target
                    GROUP BY target ORDER BY count(DISTINCT reporter) DESC, max(created) DESC LIMIT 100"""):
                print("%s  %-20s %d reports by %d players  [%s]  last %s%s%s" % (
                    *row[:6], "  BANNED" if row[6] else "", f"  kept until {row[7]}" if row[7] else ""))
        elif args.action == "backup":
            if not args.value or Path(args.value).exists():
                sys.exit("Name a new file for the backup")
            target = sqlite3.connect(args.value)
            with target:
                db.backup(target)
            ok = target.execute("PRAGMA integrity_check").fetchone()[0]
            target.close()
            print(f"Backup {args.value}: {ok}")
        elif args.action == "erase":
            if not db.execute("SELECT 1 FROM profiles WHERE uid=? AND banned=1", (args.value,)).fetchone():
                sys.exit("No banned player with this id. Others delete their account in the game.")
            for part in (Economy(args.db), Store(args.db)):
                part.erase(args.value)
                part.close()
            print(f"erase: {args.value}")
        else:
            with db:
                changed = db.execute("UPDATE profiles SET banned=? WHERE uid=?",
                                     (int(args.action == "ban"), args.value)).rowcount
            if not changed:
                sys.exit("No such player. A deleted account needs no ban: its key and recovery code no longer work.")
            print(f"{args.action}: {args.value}")
    finally:
        db.close()


if __name__ == "__main__":
    main()
