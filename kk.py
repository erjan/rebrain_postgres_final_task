# Enter your code here. Read input from STDIN. Print output to STDOUT


import itertools


n = 4
l = 'aacd'
li = ''.join([ str(ind) for ind,x in enumerate(l, start=1)])
k = 2


n = 1
l = 'b'
li = ''.join([ str(ind) for ind,x in enumerate(l, start=1)])
print(li)
k = 1

n = 9
l = 'a b c a d b z e o'
l = l.replace(' ', '')
li = ''.join([ str(ind) for ind,x in enumerate(l, start=1)])

k = 4


s = list(itertools.combinations(li, k))

dicts =[ { 'index': ind, 'value': x } for ind,x in enumerate(l, start=1) ]
dicts = [ d['index'] for d in dicts if d['value'] == 'a' ]
print(s)
print('-------------')
print('dicts')
print(dicts)


prob = 0
if len(dicts) == 0:
    print(round(0.000, 3))
else:
    for a,b in s:
        if int(a) in dicts or int(b) in dicts:
            prob+=1


    print(round(prob/len(s), 3))

