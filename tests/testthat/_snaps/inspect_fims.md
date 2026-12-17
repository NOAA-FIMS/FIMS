# inspect_fims() returns correct outputs for edge cases

    Code
      inspect_fims(default_input)
    Output
      Model
        Core: catch at age
        Years: 1-30
        Ages: 1-12, with a plus group at 12
        Length bins: 23
        Fleets: fleet1, survey1
        Categories: 1 (no partition)
      Modules
        population: Recruitment (BevertonHolt), Maturity (Logistic), Growth (EWAA),
          NaturalMortality (AgeSpecific), InitialNumbers (Equilibrium)
        fleet1: Selectivity (Logistic), Catchability (Linear)
        survey1: Selectivity (Logistic), Catchability (Linear)
      Schedule
        get_schedule(parameters, data) prints the order of events.
      Parameters: 37 fixed effects, 40 random effects
        Selectivity.fleet1.inflection_point: 1 row, 1 fixed effect
        Selectivity.fleet1.slope: 1 row, 1 fixed effect
        Selectivity.survey1.inflection_point: 1 row, 1 fixed effect
        Selectivity.survey1.slope: 1 row, 1 fixed effect
        Catchability.fleet1.log_q: 1 row, not estimated
        Fleet.fleet1.log_Fmort: 30 rows by year, 30 fixed effects
        Catchability.survey1.log_q: 1 row, 1 fixed effect
        Fleet.survey1.log_Fmort: 30 rows by year, not estimated
        Recruitment.log_rzero: 1 row, 1 fixed effect
        Recruitment.logit_steep: 1 row, not estimated
        Recruitment.log_devs: 40 rows by year, 40 random effects, iid process
        Recruitment.log_sd: 1 row, 1 fixed effect, process log_sd
        Maturity.inflection_point: 1 row, not estimated
        Maturity.slope: 1 row, not estimated
        NaturalMortality.log_M: 1 row, not estimated
        InitialNumbers.log_init_rzero_offset: 1 row, not estimated
        Population.proportion_female: 1 row, not estimated
      Data sets
                      name years    family
              fleet1_catch  1-30    dlnorm
           fleet1_age_comp  1-30 dmultinom
        fleet1_length_comp  1-30 dmultinom
             survey1_index  1-30    dlnorm
          survey1_age_comp  1-30 dmultinom
       survey1_length_comp  1-30 dmultinom

