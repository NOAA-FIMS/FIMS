#!/usr/bin/env python3
"""Development contract checks; requires Python jsonschema, not a fitting API.

Checks JSON Schema plus cross-field invariants of the narrow v0.1 slice.
Production R normalization and field-path diagnostics remain a later deliverable.
"""
from copy import deepcopy
import json
from pathlib import Path
from jsonschema import Draft202012Validator, ValidationError

HERE = Path(__file__).resolve().parent
INST = HERE.parents[1]
schema = json.loads((HERE / 'model-spec-v0.1.schema.json').read_text())
Draft202012Validator.check_schema(schema)
validator = Draft202012Validator(schema)
model = json.loads((HERE.parent / 'examples/reference-catch-at-age-iid.json').read_text())


def validate(spec):
    validator.validate(spec)
    years = spec['dimensions']['years']
    ages = spec['dimensions']['ages']
    assert years == list(range(years[0], years[-1]+1)), 'dimensions.years: consecutive ascending years'
    assert ages == list(range(ages[-1]+1)), 'dimensions.ages: consecutive ages starting at zero'
    for path, values in [('biology.weight', spec['biology']['weight']),
                         ('biology.maturity', spec['biology']['maturity']),
                         ('fleet.selectivity', spec['fleet']['selectivity']),
                         ('observations.index.selectivity', spec['observations']['index']['selectivity'])]:
        assert len(values) == len(ages), path+': age-axis length'
    assert len(spec['fleet']['annual_fishing_mortality']) == len(years), 'fleet F: year-axis length'
    process = spec['recruitment']['process']
    assert process['entry_years'] == years[1:], 'recruitment.process.entry_years: exclude initial year'
    refs = [spec['biology']['natural_mortality'], spec['initialization']['recruitment'],
            spec['recruitment']['R0'], spec['recruitment']['steepness'], process['sd'],
            spec['observations']['index']['catchability']]
    params = spec['parameters']
    assert set(refs) == set(params), 'parameters: dangling or unused parameter ID'
    assert spec['initialization']['recruitment'] == spec['recruitment']['R0'], 'initialization: shared R0'
    # Version 0.1 fixes biology, steepness and process SD; estimates only R0 and q.
    fixed = [spec['biology']['natural_mortality'], spec['recruitment']['steepness'], process['sd']]
    free = [spec['recruitment']['R0'], spec['observations']['index']['catchability']]
    assert len(set(fixed+free)) == 5, 'parameter roles: distinct except shared initialization R0'
    for key in fixed:
        assert params[key]['role'] == 'fixed', key+': fixed in first slice'
        assert params[key]['value'] > 0, key+': positive'
    h = params[spec['recruitment']['steepness']]['value']
    assert .2 < h < 1, 'recruitment.steepness: scientific domain (0.2,1)'
    for key in free:
        assert params[key]['role'] == 'estimated', key+': estimated in first slice'
    assert process['id'] not in params, 'latent process ID collides with parameter'
    assert any(w*m > 0 for w,m in zip(spec['biology']['weight'], spec['biology']['maturity'])), 'biology: positive B0'
    assert any(spec['observations']['index']['selectivity']), 'survey: positive vulnerability'
    samples = []
    for stream in ['catch', 'index']:
        seen = set()
        for sample in spec['observations'][stream]['samples']:
            year = sample['year']
            assert year in years and year not in seen, stream+': unknown or duplicate year'
            seen.add(year)
            samples.append(sample['sample_id'])
            if stream == 'catch':
                assert spec['fleet']['annual_fishing_mortality'][years.index(year)] > 0 and any(spec['fleet']['selectivity']), 'catch: zero prediction'
    assert len(set(samples)) == len(samples), 'observations: duplicate sample ID'


validate(model)
# Meaningful rejected cases span structural and scientific input errors.
mutations = [
    lambda s:s.update(optimizer='nlminb'),
    lambda s:s['units'].update(biomass='tonnes'),
    lambda s:s['biology']['weight'].pop(),
    lambda s:s['dimensions'].update(ages=[0,2,3]),
    lambda s:s['recruitment'].update(R0='missing.parameter'),
    lambda s:s['parameters']['recruitment.h'].update(value=1.1),
    lambda s:s['parameters']['biology.M'].update(value=0),
    lambda s:s['recruitment']['process']['entry_years'].insert(0,2000),
    lambda s:s['observations']['catch']['samples'][0].update(value=0),
    lambda s:s['observations']['index']['samples'][0].update(sample_id='catch.y2000'),
    lambda s:s['initialization'].update(recruitment='survey.q'),
    lambda s:s['fleet']['annual_fishing_mortality'].__setitem__(0,0),
]
for index, mutate in enumerate(mutations):
    invalid = deepcopy(model)
    mutate(invalid)
    try:
        validate(invalid)
    except (AssertionError, ValidationError):
        pass
    else:
        raise AssertionError(f'invalid case {index} accepted')
request = json.loads((INST / 'inference/targets/reference-catch-at-age-marginal-likelihood.json').read_text())
request_schema = json.loads((INST / 'inference/targets/inference-request-v0.1.schema.json').read_text())
Draft202012Validator.check_schema(request_schema)
request_validator = Draft202012Validator(request_schema)
request_validator.validate(request)
for key in ['include_priors', 'optimization_coordinate_density_jacobian']:
    invalid_request = deepcopy(request)
    invalid_request[key] = True
    try:
        request_validator.validate(invalid_request)
    except ValidationError:
        pass
    else:
        raise AssertionError(f'unsupported request {key} accepted')
assert request['model_id'] == model['model_id']
assert request['integrate'][0]['process'] == model['recruitment']['process']['id']
assert {p['id'] for p in request['free_parameters']} == {k for k,v in model['parameters'].items() if v['role']=='estimated'}
assert (INST / 'inference/targets' / request['model_file']).resolve().is_file()
assert (HERE.parent / 'examples' / model['provenance']['scientific_contract']).resolve().is_file()
print('Model/request schemas, complete example, target links and invalid-input cases passed.')

for schema_file, data_file in [
    ('model-specification/schema/model-spec-v0.2.schema.json', 'model-specification/examples/reference-estimated-sd.json'),
    ('inference/targets/inference-request-v0.2.schema.json', 'inference/targets/reference-estimated-sd-marginal-likelihood.json')]:
    new_schema = json.loads((INST / schema_file).read_text())
    Draft202012Validator.check_schema(new_schema)
    Draft202012Validator(new_schema).validate(json.loads((INST / data_file).read_text()))
print('Version 0.2 model and request schemas passed.')

for schema_file, data_file in [
    ('model-specification/schema/model-spec-v0.3.schema.json', 'model-specification/examples/reference-vb-biology.json'),
    ('inference/targets/inference-request-v0.3.schema.json', 'inference/targets/reference-vb-biology-marginal-likelihood.json')]:
    new_schema = json.loads((INST / schema_file).read_text())
    Draft202012Validator.check_schema(new_schema)
    Draft202012Validator(new_schema).validate(json.loads((INST / data_file).read_text()))
print('Version 0.3 model and request schemas passed.')

for schema_file, data_file in [
    ('model-specification/schema/model-spec-v0.4.schema.json', 'model-specification/examples/reference-growth-length-data.json'),
    ('inference/targets/inference-request-v0.4.schema.json', 'inference/targets/reference-growth-length-data-marginal-likelihood.json')]:
    new_schema = json.loads((INST / schema_file).read_text())
    Draft202012Validator.check_schema(new_schema)
    Draft202012Validator(new_schema).validate(json.loads((INST / data_file).read_text()))
print('Version 0.4 model and request schemas passed.')

for schema_file, data_file in [
    ('model-specification/schema/model-spec-v0.5.schema.json', 'model-specification/examples/reference-length-cv.json'),
    ('inference/targets/inference-request-v0.5.schema.json', 'inference/targets/reference-length-cv-marginal-likelihood.json')]:
    new_schema = json.loads((INST / schema_file).read_text())
    Draft202012Validator.check_schema(new_schema)
    Draft202012Validator(new_schema).validate(json.loads((INST / data_file).read_text()))
print('Version 0.5 model and request schemas passed.')

for schema_file, data_file in [
    ('model-specification/schema/model-spec-v0.6.schema.json', 'model-specification/examples/reference-length-weight.json'),
    ('inference/targets/inference-request-v0.6.schema.json', 'inference/targets/reference-length-weight-marginal-likelihood.json')]:
    new_schema = json.loads((INST / schema_file).read_text())
    Draft202012Validator.check_schema(new_schema)
    Draft202012Validator(new_schema).validate(json.loads((INST / data_file).read_text()))
print('Version 0.6 model and request schemas passed.')

for schema_file, data_file in [
    ('model-specification/schema/model-spec-v0.7.schema.json', 'model-specification/examples/reference-maturity.json'),
    ('inference/targets/inference-request-v0.7.schema.json', 'inference/targets/reference-maturity-marginal-likelihood.json')]:
    new_schema = json.loads((INST / schema_file).read_text())
    Draft202012Validator.check_schema(new_schema)
    Draft202012Validator(new_schema).validate(json.loads((INST / data_file).read_text()))
print('Version 0.7 model and request schemas passed.')
