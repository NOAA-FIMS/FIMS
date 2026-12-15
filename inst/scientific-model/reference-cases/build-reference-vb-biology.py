#!/usr/bin/env python3
"""Independent simulated v0.3 case; default checks, --write regenerates new assets."""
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
    model['schema_version'] = '0.3.0'
    model['model_id'] = 'reference.catch_at_age.vb_biology'
    years = list(range(1980, 2040))
    model['dimensions']['years'] = years
    model['recruitment']['process']['entry_years'] = years[1:]
    model['parameters']['recruitment.sigma'] = dict(role='estimated', support='positive', initial=.3)
    model['fleet']['annual_fishing_mortality'] = [.12+.03*math.sin(i*.3) for i in range(len(years))]
    model['observations']['catch']['sd_log'] = .03
    model['observations']['index']['sd_log'] = .05
    model['provenance']['description'] = 'Independent Python random.Random(20261215) simulation: R0=1000, q=0.01, sigma=0.45; native IID normal recruitment draws followed by lognormal catch/index draws. Generator: build-reference-vb-biology.py. One realization, not calibration evidence.'
    model['provenance']['scientific_contract'] = '../../scientific-model/equations/reference-vb-biology-v0.3.md'
    model['units']['length'] = 'cm'
    coefficients = dict(linf=80., k=.2, t0=-.5, cv=.1, alpha=1e-5, beta=3., l50=40., slope=.2)
    for key,value in coefficients.items():
        model['parameters']['biology.'+key] = dict(role='fixed',value=value)
    model['biology'] = dict(type='vb_normal_length',natural_mortality='biology.M',
        growth={k:'biology.'+k for k in ['linf','k','t0','cv']},
        length_weight={k:'biology.'+k for k in ['alpha','beta']},
        maturity={k:'biology.'+k for k in ['l50','slope']},length_edges=list(range(0,101,5)),
        evaluation_fraction=.5,tail_policy='fold_into_terminal_bins')
    rng = random.Random(20261215)
    sigma, r0, q, M, h = .45, 1000., .01, .2, .75
    u = [rng.gauss(0, sigma) for _ in years[1:]]
    ages = model['dimensions']['ages']
    c = coefficients
    means = [c['linf']*(-math.expm1(-c['k']*(a+.5-c['t0']))) for a in ages]
    sds = [mean*c['cv'] for mean in means]
    centers = [2.5+5*l for l in range(20)]
    weight = [c['alpha']*length**c['beta'] for length in centers]
    mat = [1/(1+math.exp(-c['slope']*(length-c['l50']))) for length in centers]
    probability = []
    for mean,sd in zip(means,sds):
        cdf = [0.] + [.5*math.erfc(-(cut-mean)/(sd*math.sqrt(2))) for cut in range(5,100,5)] + [1.]
        probability.append([cdf[i+1]-cdf[i] for i in range(20)])
    w = [sum(p*ww for p,ww in zip(row,weight)) for row in probability]
    maturity = [sum(p*mm for p,mm in zip(row,mat)) for row in probability]
    reproductive = [sum(p*ww*mm for p,ww,mm in zip(row,weight,mat)) for row in probability]
    products = dict(mean_length=means,sd_length=sds,length_centers=centers,
        probability_length=probability,weight_at_length=weight,maturity_at_length=mat,
        mean_weight=w,mature_fraction=maturity,reproductive_output=reproductive)
    sel = model['fleet']['selectivity']; v = model['observations']['index']['selectivity']
    n = [r0*math.exp(-M*a) for a in ages]; n[-1] /= -math.expm1(-M)
    b0 = sum(nn*math.exp(-.25*M)*rr for nn,rr in zip(n,reproductive))
    trajectory = []
    for i,year in enumerate(years):
        f = model['fleet']['annual_fishing_mortality'][i]
        z = [M+f*s for s in sel]
        survivors = [nn*math.exp(-zz) for nn,zz in zip(n,z)]
        catch = sum(nn*f*s/zz*(-math.expm1(-zz))*ww for nn,s,zz,ww in zip(n,sel,z,w))
        b = sum(nn*math.exp(-.25*zz)*rr for nn,zz,rr in zip(n,z,reproductive))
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
    case = dict(case_version='0.3.0',model_id=model['model_id'],seed=20261215,
        method='Independent Python standard-library simulation and scalar recurrence',
        evaluation_parameters={'recruitment.R0':r0,'recruitment.sigma':sigma,'survey.q':q,'recruitment.dev':u},
        biology_products=products,unfished_spawning_biomass=b0,trajectory=trajectory,factors=factors,
        joint_negative_log_density=sum(f['negative_log_density'] for f in factors),
        tolerance=dict(absolute=1e-9,relative=1e-12))
    request = json.loads((INST / 'inference/targets/reference-catch-at-age-marginal-likelihood.json').read_text())
    request['request_version'] = '0.3.0'; request['model_id'] = model['model_id']
    request['model_file'] = '../../model-specification/examples/reference-vb-biology.json'
    request['free_parameters'].append(dict(id='recruitment.sigma',working_transform='log'))
    return [(INST/'model-specification/examples/reference-vb-biology.json',model),
            (HERE/'reference-vb-biology-v0.3.json',case),
            (INST/'inference/targets/reference-vb-biology-marginal-likelihood.json',request)]
if __name__ == '__main__':
    if sys.argv[1:] not in ([],['--write']): raise SystemExit('usage: build-reference-vb-biology.py [--write]')
    for path,value in build():
        if sys.argv[1:]: path.write_text(json.dumps(value,indent=2)+'\n')
        else: assert json.loads(path.read_text()) == value, str(path)
    print('VB-biology simulated inputs and independent reference verified.')
