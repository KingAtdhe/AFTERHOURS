import sys,unittest
root=sys.argv[1]; sys.path.insert(0,root+"/server")
f=root+"/server/test_room.py"; s=open(f).read()
a='        for role, proc, (out, _) in zip(("one", "two"), procs, results):\n'
assert a in s
s=s.replace(a,'        for r,p,(o,_) in zip(("one","two"),procs,results): print("=== ",r,"code",p.returncode,"\\n","\\n".join(o.decode(errors="replace").splitlines()[-7:]))\n'+a)
g={"__name__":"tr","__file__":f}; import types; m=types.ModuleType("tr"); m.__file__=f; sys.modules["tr"]=m
exec(compile(s,f,"exec"),m.__dict__)
r=unittest.TextTestRunner(stream=open("/dev/null","w")).run(m.RoomTest("test_two_games")); print("PASS" if r.wasSuccessful() else "FAIL")
