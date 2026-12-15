#!/usr/bin/env python3
"""Independent v0.4 growth/counts reference; no FIMS or RTMB imports."""
import json
import math
from pathlib import Path
import random
import sys
HERE=Path(__file__).resolve().parent
INST=HERE.parents[1]
def build():
    builder=HERE/'build-reference-vb-biology.py'
    scope={'__name__':'reference_builder','__file__':str(builder)}
    exec(compile(builder.read_text(),str(builder),'exec'),scope)
    (_,model),(_,case),(_,request)=scope['build']()
    model['schema_version']='0.4.0';model['model_id']='reference.catch_at_age.estimable_growth'
    model['parameters']['biology.linf']=dict(role='estimated',support='positive',initial=72)
    model['parameters']['biology.k']=dict(role='estimated',support='positive',initial=.24)
    model['provenance']['description']+=' Additional independent random.Random(20261216) length-at-age samples: 200 unselected fish for each age 0-10, at year 2010; Linf/k estimated. Generator: build-reference-growth-length-data.py.'
    model['provenance']['scientific_contract']='../../scientific-model/equations/reference-growth-length-data-v0.4.md'
    rng=random.Random(20261216);samples=[];factors=[]
    biology=case['biology_products'];cuts=model['biology']['length_edges'][1:-1]
    for age in model['dimensions']['ages']:
        counts=[0]*20
        for _ in range(200):
            length=rng.gauss(biology['mean_length'][age],biology['sd_length'][age])
            counts[sum(length>=cut for cut in cuts)]+=1
        key=f'length_age.a{age:02d}.y2010'
        samples.append(dict(sample_id=key,year=2010,age=age,counts=counts))
        nll=sum(math.lgamma(n+1) for n in counts)-math.lgamma(sum(counts)+1)
        nll-=sum(n*math.log(p) for n,p in zip(counts,biology['probability_length'][age]) if n)
        factors.append(dict(id=key,negative_log_density=nll))
    model['observations']['length_at_age']=dict(distribution='multinomial',sampling='independent_unselected_conditional_on_age',samples=samples)
    case['case_version']='0.4.0';case['model_id']=model['model_id'];case['length_sample_seed']=20261216
    case['evaluation_parameters'].update({'biology.linf':80.,'biology.k':.2})
    case['factors']=case['factors'][:120]+factors+case['factors'][120:]
    case['joint_negative_log_density']=sum(f['negative_log_density'] for f in case['factors'])
    request['request_version']='0.4.0';request['model_id']=model['model_id']
    request['model_file']='../../model-specification/examples/reference-growth-length-data.json'
    request['free_parameters'] += [dict(id='biology.linf',working_transform='log'),dict(id='biology.k',working_transform='log')]
    return [(INST/'model-specification/examples/reference-growth-length-data.json',model),
        (HERE/'reference-growth-length-data-v0.4.json',case),
        (INST/'inference/targets/reference-growth-length-data-marginal-likelihood.json',request)]
if __name__=='__main__':
    if sys.argv[1:] not in ([],['--write']):raise SystemExit('usage: build-reference-growth-length-data.py [--write]')
    for path,value in build():
        if sys.argv[1:]:path.write_text(json.dumps(value,indent=2)+'\n')
        else:assert json.loads(path.read_text())==value,str(path)
    print('Estimated growth / length-at-age inputs and independent reference verified.')
