import json,re,sys
e=sys.argv[1];q=float(sys.argv[2]) if len(sys.argv)>2 else .6
m=json.load(open(e+'/meta.json'));by={l['id']:l for l in m['lines']}
s=open(e+'/scene.js').read();s=s[s.index('const shots=['):]
at=lambda i:by[i]['s'];en=lambda i:by[i]['e']
def wd(i,w,o=0):return next(x[1] for x in by[i]['words'] if x[0].startswith(w))+o
A=sorted(eval(x) for x in re.findall(r"^\{a:(.+?),s:",s,re.M))
print(*[round(a+(b-a)*q,2) for a,b in zip(A,A[1:]+[m['dur']])])
