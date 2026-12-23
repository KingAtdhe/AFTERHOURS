cd /home/claude/wt/style; for n in "$@"; do python3 tools/people_marks.py draw $n && /tmp/mp/v/bin/python tools/people_marks.py find $n 2>&1 | grep -v "^W0\|^I0\|INFO\|WARN"; done
