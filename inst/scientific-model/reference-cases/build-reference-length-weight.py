#!/usr/bin/env python3
"""Independent v0.6 length-weight data and normalized density reference."""
import json
import math
from pathlib import Path
import random
import sys
HERE=Path(__file__).resolve().parent
INST=HERE.parents[1]
def build():
    model=json.loads((INST/'model-specification/examples/reference-length-cv.json').read_text())
    case=json.loads((HERE/'reference-length-cv-v0.5.json').read_text())
    request=json.loads((INST/'inference/targets/reference-length-cv-marginal-likelihood.json').read_text())
    model['schema_version']='0.6.0';model['model_id']='reference.catch_at_age.length_weight'
    model['parameters'].pop('biology.alpha')
    model['parameters']['biology.weight_ref']=dict(role='estimated',support='positive',initial=1.1)
    model['parameters']['biology.beta']=dict(role='estimated',support='positive',initial=2.8)
    model['biology']['length_weight'].update(alpha='biology.weight_ref',reference_length=50)
    model['provenance']['description']+=' Independent random.Random(20261217) individual weight samples at 41 exact lengths 10-90 cm, conditional log SD=0.08, generating weight at 50 cm=1.25 kg/fish and exponent=3. Generator: build-reference-length-weight.py.'
    model['provenance']['scientific_contract']='../../scientific-model/equations/reference-length-weight-v0.6.md'
    rng=random.Random(20261217);samples=[];factors=[];sd=.08
    for i in range(41):
        length=10+2*i;mu=1.25*(length/50)**3
        weight=math.exp(math.log(mu)-sd*sd/2+rng.gauss(0,sd))
        key=f'length_weight.{i:03d}.y2010'
        samples.append(dict(sample_id=key,year=2010,length=length,weight=weight))
        residual=(math.log(weight)-math.log(mu)+sd*sd/2)/sd
        nll=math.log(weight)+math.log(sd)+.5*math.log(2*math.pi)+.5*residual*residual
        factors.append(dict(id=key,negative_log_density=nll))
    model['observations']['length_weight']=dict(distribution='lognormal',mean='arithmetic',sampling='independent_conditional_on_exact_length',sd_log=sd,samples=samples)
    case['case_version']='0.6.0';case['model_id']=model['model_id'];case['weight_sample_seed']=20261217
    case['evaluation_parameters'].update({'biology.weight_ref':1.25,'biology.beta':3.})
    case['factors']=case['factors'][:131]+factors+case['factors'][131:]
    case['joint_negative_log_density']=sum(f['negative_log_density'] for f in case['factors'])
    request['request_version']='0.6.0';request['model_id']=model['model_id']
    request['model_file']='../../model-specification/examples/reference-length-weight.json'
    request['free_parameters'] += [dict(id='biology.weight_ref',working_transform='log'),dict(id='biology.beta',working_transform='log')]
    return [(INST/'model-specification/examples/reference-length-weight.json',model),
        (HERE/'reference-length-weight-v0.6.json',case),
        (INST/'inference/targets/reference-length-weight-marginal-likelihood.json',request)]
if __name__=='__main__':
    if sys.argv[1:] not in ([],['--write']):raise SystemExit('usage: build-reference-length-weight.py [--write]')
    for path,value in build():
        if sys.argv[1:]:path.write_text(json.dumps(value,indent=2)+'\n')
        else:assert json.loads(path.read_text())==value,str(path)
    print('Reference-length weight data and independent likelihood verified.')
