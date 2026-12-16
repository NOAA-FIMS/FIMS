#!/usr/bin/env python3
"""Independent simulated v0.2 case; default checks, --write regenerates new assets."""
import copy
import json
import math
from pathlib import Path
import random
import sys
HERE = Path(__file__).resolve().parent
INST = HERE.parents[1]
def build():
    model = json.loads((INST / 'model-specification/examples/reference-catch-at-age-iid.json').read_text())
    model['schema_version'] = '0.2.0'
    model['model_id'] = 'reference.catch_at_age.estimated_sd'
    years = list(range(1980, 2040))
    model['dimensions']['years'] = years
    model['recruitment']['process']['entry_years'] = years[1:]
    model['parameters']['recruitment.sigma'] = dict(role='estimated', support='positive', initial=.3)
    model['fleet']['annual_fishing_mortality'] = [.12+.03*math.sin(i*.3) for i in range(len(years))]
    model['observations']['catch']['sd_log'] = .03
    model['observations']['index']['sd_log'] = .05
    model['provenance']['description'] = 'Independent Python random.Random(20261215) simulation: R0=1000, q=0.01, sigma=0.45; native IID normal recruitment draws followed by lognormal catch/index draws. Generator: build-reference-estimated-sd.py. One realization, not calibration evidence.'
    model['provenance']['scientific_contract'] = '../../scientific-model/equations/reference-estimated-sd-v0.2.md'
    rng = random.Random(20261215)
    sigma, r0, q, M, h = .45, 1000., .01, .2, .75
    u = [rng.gauss(0, sigma) for _ in years[1:]]
    ages = model['dimensions']['ages']
    w = model['biology']['weight']; maturity = model['biology']['maturity']
    sel = model['fleet']['selectivity']; v = model['observations']['index']['selectivity']
    n = [r0*math.exp(-M*a) for a in ages]; n[-1] /= -math.expm1(-M)
    b0 = sum(nn*math.exp(-.25*M)*ww*mm for nn,ww,mm in zip(n,w,maturity))
    trajectory = []
    for i,year in enumerate(years):
        f = model['fleet']['annual_fishing_mortality'][i]
        z = [M+f*s for s in sel]
        survivors = [nn*math.exp(-zz) for nn,zz in zip(n,z)]
        catch = sum(nn*f*s/zz*(-math.expm1(-zz))*ww for nn,s,zz,ww in zip(n,sel,z,w))
        b = sum(nn*math.exp(-.25*zz)*ww*mm for nn,zz,ww,mm in zip(n,z,w,maturity))
        index = q*sum(nn*math.exp(-.5*zz)*ww*vv for nn,zz,ww,vv in zip(n,z,w,v))
        trajectory.append(dict(year=year,numbers_start=n[:],spawning_biomass=b,catch_biomass=catch,index=index))
        if i+1<len(years):
            rbar = 4*h*r0*b/(b0*(1-h)+(5*h-1)*b)
            n = [rbar*math.exp(u[i]-sigma*sigma/2)] + survivors[:-1]
            n[-1] += survivors[-1]
    factors = []
    for stream,field in [('catch','catch_biomass'),('index','index')]:
        sd = model['observations'][stream]['sd_log']; samples = []
        for row in trajectory:
            value = math.exp(math.log(row[field])-sd*sd/2+rng.gauss(0,sd))
            key = f'{stream}.y{row["year"]}'
            samples.append(dict(sample_id=key,year=row['year'],value=value))
            residual = (math.log(value)-math.log(row[field])+sd*sd/2)/sd
            factors.append(dict(id=key,negative_log_density=math.log(value)+math.log(sd)+.5*math.log(2*math.pi)+.5*residual*residual))
        model['observations'][stream]['samples'] = samples
    for year,dev in zip(years[1:],u):
        factors.append(dict(id=f'recruitment.dev.y{year}',negative_log_density=math.log(sigma)+.5*math.log(2*math.pi)+dev*dev/(2*sigma*sigma)))
    case = dict(case_version='0.2.0',model_id=model['model_id'],seed=20261215,
        method='Independent Python standard-library simulation and scalar recurrence',
        evaluation_parameters={'recruitment.R0':r0,'recruitment.sigma':sigma,'survey.q':q,'recruitment.dev':u},
        unfished_spawning_biomass=b0,trajectory=trajectory,factors=factors,
        joint_negative_log_density=sum(f['negative_log_density'] for f in factors),
        tolerance=dict(absolute=1e-9,relative=1e-12))
    request = json.loads((INST / 'inference/targets/reference-catch-at-age-marginal-likelihood.json').read_text())
    request['request_version'] = '0.2.0'; request['model_id'] = model['model_id']
    request['model_file'] = '../../model-specification/examples/reference-estimated-sd.json'
    request['free_parameters'].append(dict(id='recruitment.sigma',working_transform='log'))
    return [(INST/'model-specification/examples/reference-estimated-sd.json',model),
            (HERE/'reference-estimated-sd-v0.2.json',case),
            (INST/'inference/targets/reference-estimated-sd-marginal-likelihood.json',request)]
if __name__ == '__main__':
    if sys.argv[1:] not in ([],['--write']): raise SystemExit('usage: build-reference-estimated-sd.py [--write]')
    for path,value in build():
        if sys.argv[1:]: path.write_text(json.dumps(value,indent=2)+'\n')
        else: assert json.loads(path.read_text()) == value, str(path)
    print('Estimated-SD simulated inputs and independent reference verified.')
