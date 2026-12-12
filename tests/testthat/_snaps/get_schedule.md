# get_schedule() works with correct inputs

    Code
      get_schedule(two_sex, two_sex_data)
    Output
      Categories
       row    sex
         1 female
         2   male
      Schedule, years 1
       order fraction    kind            name categories             run
           1      0.0   rates       mortality        all       mortality
           2      0.0 observe          fleet1        all          survey
           3      0.4 observe spawning_output        all spawning_output
           4      0.5 observe         survey1        all          survey
           5      1.0 observe          fleet1        all           catch
           6      1.0 observe         survey1        all           catch
      Schedule, years 2-30
       order fraction    kind                         name categories             run
           1      0.0  change                       ageing        all          ageing
           2      0.0  change recruitment (spawning y - 1)        all     recruitment
           3      0.0   rates                    mortality        all       mortality
           4      0.0 observe                       fleet1        all          survey
           5      0.4 observe              spawning_output        all spawning_output
           6      0.5 observe                      survey1        all          survey
           7      1.0 observe                       fleet1        all           catch
           8      1.0 observe                      survey1        all           catch

