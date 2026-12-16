#!/usr/bin/env python3
"""Reuse the independent v0.4 realization, with CV free in a new v0.5 contract."""
import json
from pathlib import Path
import sys
HERE=Path(__file__).resolve().parent
INST=HERE.parents[1]
def build():
    builder=HERE/'build-reference-growth-length-data.py'
    scope={'__name__':'growth_reference_builder','__file__':str(builder)}
    exec(compile(builder.read_text(),str(builder),'exec'),scope)
    (_,model),(_,case),(_,request)=scope['build']()
    model['schema_version']='0.5.0';model['model_id']='reference.catch_at_age.length_cv'
    model['parameters']['biology.cv']=dict(role='estimated',support='positive',initial=.12)
    model['provenance']['description']+=' Same observations retained with length CV estimated. Generator: build-reference-length-cv.py.'
    model['provenance']['scientific_contract']='../../scientific-model/equations/reference-length-cv-v0.5.md'
    case['case_version']='0.5.0';case['model_id']=model['model_id']
    case['evaluation_parameters']['biology.cv']=.1
    request['request_version']='0.5.0';request['model_id']=model['model_id']
    request['model_file']='../../model-specification/examples/reference-length-cv.json'
    request['free_parameters'].append(dict(id='biology.cv',working_transform='log'))
    return [(INST/'model-specification/examples/reference-length-cv.json',model),
        (HERE/'reference-length-cv-v0.5.json',case),
        (INST/'inference/targets/reference-length-cv-marginal-likelihood.json',request)]
if __name__=='__main__':
    if sys.argv[1:] not in ([],['--write']):raise SystemExit('usage: build-reference-length-cv.py [--write]')
    for path,value in build():
        if sys.argv[1:]:path.write_text(json.dumps(value,indent=2)+'\n')
        else:assert json.loads(path.read_text())==value,str(path)
    print('Length-CV estimation inputs and unchanged independent realization verified.')
