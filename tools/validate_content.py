#!/usr/bin/env python3
"""Check JSON story pack structure and cross-references before launching Godot."""
from pathlib import Path
import json, sys
from collections import deque
ROOT=Path(__file__).resolve().parents[1]/'content'
errors=[]
def require(ok,where,msg):
    if not ok:errors.append(f'{where}: {msg}')
def read(name):return json.loads((ROOT/name).read_text())
def ids(rows,key='id',where='list'):
    result=set()
    for row in rows:
        ident=row.get(key)
        require(isinstance(ident,str) and bool(ident) and ident not in result,where,f'missing/duplicate {key}: {ident}')
        result.add(ident)
    return result
def validate():
    catalog=read('catalog.json');events=read('events.json');interactions=read('interactions.json')
    realms=read('realms.json');puzzles=read('puzzles.json');rituals=read('rituals.json')
    item_ids=ids(catalog,where='catalog');ids(events,where='events');ids(interactions,where='interactions');ids(rituals,where='rituals')
    triggers={r.get('on') for r in events}
    conds={'day_gte','day_lte','min_score','min_money','min_morale','flag','not_flag','all_flags','any_flags','item','match'}
    payload={'dialogue':('speaker','text'),'choice':('speaker','text','options'),'set_flag':('key',),'grant':('item',),'funds':('amount',),'contamination':('kind','count'),'clear_micro':(),'toast':('text',),'haunt':('duration',),'spawn_gnome':(),'shift_objects':(),'prop_move':('node','delta'),'embody':('target',),'puzzle':('id',),'realm':('id',)}
    def actions(rows,where):
        for i,a in enumerate(rows):
            loc=f'{where}/{i}';op=a.get('op')
            require(op in payload,loc,f'unknown op {op}')
            for field in payload.get(op,()):
                require(field in a,loc,f'missing {field}')
            if op=='grant':require(a.get('item') in item_ids,loc,'unknown catalog item')
            if op=='realm':require(a.get('id') in realms,loc,'unknown realm')
            if op=='puzzle':require(a.get('id') in puzzles,loc,'unknown puzzle')
            if op=='contamination':
                require(a.get('kind') in ('ordinary','rust','trace','micro'),loc,'invalid contamination kind')
                require(isinstance(a.get('count'),int) and a['count']>=0,loc,'count must be a nonnegative integer')
            if op=='choice':
                require(bool(a.get('options')),loc,'choice must have options')
                for j,option in enumerate(a.get('options',[])):
                    require(bool(option.get('text')),loc,f'choice {j} needs text')
                    actions(option.get('actions',[]),f'{loc}/choice{j}')
    for item in catalog:
        loc='catalog/'+item['id']
        require(item.get('type') in ('tool','relic','consumable','upgrade'),loc,'invalid item type')
        require(isinstance(item.get('price'),int) and item['price']>=0,loc,'price must be a nonnegative integer')
        require(isinstance(item.get('day'),int) and item['day']>=1,loc,'day must be positive')
    for rule in events:
        loc='event/'+rule['id']
        require(isinstance(rule.get('on'),str),loc,'missing event trigger')
        for cond in rule.get('when',{}):require(cond in conds,loc,f'unknown condition {cond}')
        actions(rule.get('actions',[]),loc)
    for name,r in realms.items():
        loc='realm/'+name;grid=r.get('map',[])
        require(r.get('enemy') in ('gnome','micro','stellar'),loc,'unknown enemy theme')
        if not grid or not grid[0] or not all(len(row)==len(grid[0]) for row in grid):
            require(False,loc,'map must be rectangular and nonempty');continue
        chars=''.join(grid)
        require(set(chars)<=set('#.PB'),loc,'illegal map tile')
        require(chars.count('P')==1,loc,'exactly one P spawn required')
        require(chars.count('B')>=1,loc,'at least one B enemy required')
        require(all(c=='#' for c in grid[0]+grid[-1]) and all(row[0]==row[-1]=='#' for row in grid),loc,'map must be enclosed')
        if chars.count('P')==1:
            spawn=next((x,z) for z,row in enumerate(grid) for x,c in enumerate(row) if c=='P')
            distances={spawn};todo=deque([spawn])
            while todo:
                x,z=todo.popleft()
                for dx,dz in ((1,0),(-1,0),(0,1),(0,-1)):
                    nx,nz=x+dx,z+dz
                    if 0<=nz<len(grid) and 0<=nx<len(grid[0]) and grid[nz][nx]!='#' and (nx,nz) not in distances:
                        distances.add((nx,nz));todo.append((nx,nz))
            require(all((x,z) in distances for z,row in enumerate(grid) for x,c in enumerate(row) if c=='B'),loc,'unreachable enemy')
    for name,p in puzzles.items():
        loc='puzzle/'+name;tokens=ids(p.get('symbols',[]),'token',loc)
        require(p.get('realm') in realms,loc,'unknown destination realm')
        require(bool(p.get('solution')) and all(x in tokens for x in p.get('solution',[])),loc,'invalid symbol solution')
    for obj in interactions:
        loc='object/'+obj['id'];p=obj.get('position',[])
        require(len(p)==3 and all(isinstance(x,(int,float)) for x in p),loc,'position must have three numbers')
        require(obj.get('action') in ('flush','lid','event'),loc,'unknown interaction action')
        if obj.get('action')=='event':require(obj.get('event') in triggers,loc,'interaction has no event rule')
    for ritual in rituals:
        loc='ritual/'+ritual['id'];sequence=ritual.get('sequence',[])
        require(0<len(sequence)<=12 and set(sequence)<=set('SL'),loc,'invalid flush sequence')
        require(ritual.get('event') in triggers,loc,'ritual has no event rule')
    if errors:
        print('\n'.join(errors),file=sys.stderr);return 1
    print(f'PASS: {len(events)} event rules, {len(catalog)} catalog items, {len(realms)} reachable maps, {len(interactions)} interactions, {len(puzzles)} puzzles, {len(rituals)} rituals')
    return 0
if __name__=='__main__':
    try:sys.exit(validate())
    except (ValueError,TypeError,KeyError,AttributeError) as exc:raise SystemExit(f'Invalid content: {exc}')
