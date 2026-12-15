#!/usr/bin/env python3
"""Independent scalar reference, with no FIMS/RTMB imports.

Run without arguments to check saved states and example observations.
Use --write explicitly to regenerate expected values after scientific review.
"""
import json
import math
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
INST = HERE.parents[1]
MODEL = INST / 'model-specification/examples/reference-catch-at-age-iid.json'
CASE = HERE / 'reference-catch-at-age-v0.1.json'


def evaluate(model):
    ages = model['dimensions']['ages']
    years = model['dimensions']['years']
    weight = model['biology']['weight']
    maturity = model['biology']['maturity']
    selection = model['fleet']['selectivity']
    survey = model['observations']['index']['selectivity']
    r0, q = 1000.0, 0.01
    parameters = model['parameters']
    mortality = parameters[model['biology']['natural_mortality']]['value']
    h = parameters[model['recruitment']['steepness']]['value']
    sigma = parameters[model['recruitment']['process']['sd']]['value']
    spawn = model['timing']['spawning_fraction']
    sample = model['timing']['survey_fraction']
    numbers = [r0 * math.exp(-mortality * a) for a in ages]
    numbers[-1] /= -math.expm1(-mortality)
    b0 = sum(n * math.exp(-spawn * mortality) * w * m
             for n, w, m in zip(numbers, weight, maturity))
    rows = []
    for i, year in enumerate(years):
        fishing = model['fleet']['annual_fishing_mortality'][i]
        z = [mortality + fishing * s for s in selection]
        survivors = [n * math.exp(-rate) for n, rate in zip(numbers, z)]
        catches = [n * fishing * s / rate * -math.expm1(-rate)
                   for n, s, rate in zip(numbers, selection, z)]
        deaths = [n * mortality / rate * -math.expm1(-rate)
                  for n, rate in zip(numbers, z)]
        for n, alive, caught, dead in zip(numbers, survivors, catches, deaths):
            assert math.isclose(n, alive + caught + dead, rel_tol=1e-14)
        biomass = sum(n * math.exp(-spawn * rate) * w * m
                      for n, rate, w, m in zip(numbers, z, weight, maturity))
        index = q * sum(n * math.exp(-sample * rate) * w * v
                        for n, rate, w, v in zip(numbers, z, weight, survey))
        rows.append(dict(year=year, numbers_start=numbers[:],
                         spawning_biomass=biomass,
                         catch_biomass=sum(c*w for c, w in zip(catches, weight)),
                         index=index))
        expected = 4*h*r0*biomass / (b0*(1-h)+(5*h-1)*biomass)
        numbers = [expected * math.exp(-sigma*sigma/2)] + survivors[:-1]
        numbers[-1] += survivors[-1]
    def bh(b):
        return 4*h*r0*b / (b0*(1-h)+(5*h-1)*b)
    assert math.isclose(bh(b0), r0, rel_tol=1e-14)
    assert math.isclose(bh(.2*b0), h*r0, rel_tol=1e-14)
    assert bh(0) == 0
    factors = []
    for stream, field in [('catch', 'catch_biomass'), ('index', 'index')]:
        sd = model['observations'][stream]['sd_log']
        by_year = {r['year']:r for r in rows}
        for sample in model['observations'][stream]['samples']:
            x = sample['value']
            mean = by_year[sample['year']][field]
            residual = (math.log(x)-math.log(mean)+sd*sd/2)/sd
            nll = math.log(x)+math.log(sd)+.5*math.log(2*math.pi)+.5*residual**2
            factors.append({'id':sample['sample_id'], 'negative_log_density':nll})
    for year in model['recruitment']['process']['entry_years']:
        factors.append({'id':f'recruitment.dev.y{year}',
                        'negative_log_density':math.log(sigma)+.5*math.log(2*math.pi)})
    return dict(case_version='0.1.0', model_id=model['model_id'],
                method='Independent Python standard-library scalar recurrence; generator: build-reference-catch-at-age.py',
                evaluation_parameters={'recruitment.R0':r0, 'survey.q':q,
                                       'recruitment.dev':[0]*9},
                unfished_spawning_biomass=b0,
                tolerance={'absolute':1e-9, 'relative':1e-12}, trajectory=rows,
                factors=factors, joint_negative_log_density=sum(f['negative_log_density'] for f in factors))


def compare(actual, expected, path='case'):
    if isinstance(expected, dict):
        assert actual.keys() == expected.keys(), path
        for key in expected:
            compare(actual[key], expected[key], path+'.'+key)
    elif isinstance(expected, list):
        assert len(actual) == len(expected), path
        for i, (a, e) in enumerate(zip(actual, expected)):
            compare(a, e, f'{path}[{i}]')
    elif isinstance(expected, (int, float)):
        assert math.isclose(actual, expected, rel_tol=1e-12, abs_tol=1e-9), path
    else:
        assert actual == expected, path


if __name__ == '__main__':
    model = json.loads(MODEL.read_text())
    result = evaluate(model)
    if sys.argv[1:] == ['--write']:
        CASE.write_text(json.dumps(result, indent=2)+'\n')
    elif sys.argv[1:]:
        raise SystemExit('usage: build-reference-catch-at-age.py [--write]')
    else:
        compare(json.loads(CASE.read_text()), result)
    by_year = {row['year']:row for row in result['trajectory']}
    for stream, prediction in [('catch','catch_biomass'),('index','index')]:
        for observation in model['observations'][stream]['samples']:
            compare(observation['value'], by_year[observation['year']][prediction],
                    observation['sample_id'])
    print('Reference states, plus-group recurrence, conservation, BH identities, 20 observations and 29 density factors passed.')
