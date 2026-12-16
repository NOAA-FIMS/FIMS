#!/usr/bin/env python3
"""Independent exact-length maturity counts and normalized binomial reference."""
import json
import math
from pathlib import Path
import random
import sys
HERE=Path(__file__).resolve().parent
INST=HERE.parents[1]
def build():
    model=json.loads((INST/'model-specification/examples/reference-length-weight.json').read_text())
    case=json.loads((HERE/'reference-length-weight-v0.6.json').read_text())
    request=json.loads((INST/'inference/targets/reference-length-weight-marginal-likelihood.json').read_text())
    model['schema_version']='0.7.0';model['model_id']='reference.catch_at_age.maturity'
    model['parameters']['biology.l50']=dict(role='estimated',support='positive',initial=38)
    model['parameters']['biology.slope']=dict(role='estimated',support='positive',initial=.15)
    model['provenance']['description']+=' Independent random.Random(20261218) maturity samples: 60 fish at each exact length 15,20,...,65 cm, generating L50=40 cm and slope=0.2/cm. Generator: build-reference-maturity.py.'
    model['provenance']['scientific_contract']='../../scientific-model/equations/reference-maturity-v0.7.md'
    rng=random.Random(20261218);samples=[];factors=[]
    softplus=lambda x:max(x,0)+math.log1p(math.exp(-abs(x)))
    for i in range(11):
        length=15+5*i;eta=.2*(length-40);probability=1/(1+math.exp(-eta))
        examined=60;mature=sum(rng.random()<probability for _ in range(examined))
        key=f'maturity.{i:03d}.y2010'
        samples.append(dict(sample_id=key,year=2010,length=length,mature=mature,examined=examined))
        nll=math.lgamma(mature+1)+math.lgamma(examined-mature+1)-math.lgamma(examined+1)+mature*softplus(-eta)+(examined-mature)*softplus(eta)
        factors.append(dict(id=key,negative_log_density=nll))
    model['observations']['maturity']=dict(distribution='binomial',sampling='independent_unselected_conditional_on_exact_length',classification='error_free',samples=samples)
    case['case_version']='0.7.0';case['model_id']=model['model_id'];case['maturity_sample_seed']=20261218
    case['evaluation_parameters'].update({'biology.l50':40.,'biology.slope':.2})
    case['factors']=case['factors'][:172]+factors+case['factors'][172:]
    case['joint_negative_log_density']=sum(f['negative_log_density'] for f in case['factors'])
    request['request_version']='0.7.0';request['model_id']=model['model_id']
    request['model_file']='../../model-specification/examples/reference-maturity.json'
    request['free_parameters'] += [dict(id='biology.l50',working_transform='log'),dict(id='biology.slope',working_transform='log')]
    return [(INST/'model-specification/examples/reference-maturity.json',model),
        (HERE/'reference-maturity-v0.7.json',case),
        (INST/'inference/targets/reference-maturity-marginal-likelihood.json',request)]
if __name__=='__main__':
    if sys.argv[1:] not in ([],['--write']):raise SystemExit('usage: build-reference-maturity.py [--write]')
    for path,value in build():
        if sys.argv[1:]:path.write_text(json.dumps(value,indent=2)+'\n')
        else:assert json.loads(path.read_text())==value,str(path)
    print('Maturity data and independent binomial reference verified.')
