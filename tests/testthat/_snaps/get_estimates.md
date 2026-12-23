# `get_estimates()` works with deterministic run

    Code
      estimates_snapshot <- dplyr::select(FIMS:::estimates_big_unoptimized,
      -estimated, -expected, -uncertainty, -gradient, -likelihood, -log_like_cv)
      estimates_snapshot_lines <- capture.output(print(estimates_snapshot, n = 320,
        width = Inf))
      cat(trimws(estimates_snapshot_lines, which = "right"), sep = "\n")
    Output
      # A tibble: 13,608 x 19
          module_name      module_id module_type  label                type   type_id
          <chr>                <int> <chr>        <chr>                <chr>    <int>
        1 Selectivity              1 Logistic     inflection_point     vector      NA
        2 Selectivity              1 Logistic     slope                vector      NA
        3 Selectivity              2 Logistic     inflection_point     vector      NA
        4 Selectivity              2 Logistic     slope                vector      NA
        5 Catchability             1 Linear       q                    vector      NA
        6 Fleet                    1 <NA>         Fmort                vector      NA
        7 Fleet                    1 <NA>         Fmort                vector      NA
        8 Fleet                    1 <NA>         Fmort                vector      NA
        9 Fleet                    1 <NA>         Fmort                vector      NA
       10 Fleet                    1 <NA>         Fmort                vector      NA
       11 Fleet                    1 <NA>         Fmort                vector      NA
       12 Fleet                    1 <NA>         Fmort                vector      NA
       13 Fleet                    1 <NA>         Fmort                vector      NA
       14 Fleet                    1 <NA>         Fmort                vector      NA
       15 Fleet                    1 <NA>         Fmort                vector      NA
       16 Fleet                    1 <NA>         Fmort                vector      NA
       17 Fleet                    1 <NA>         Fmort                vector      NA
       18 Fleet                    1 <NA>         Fmort                vector      NA
       19 Fleet                    1 <NA>         Fmort                vector      NA
       20 Fleet                    1 <NA>         Fmort                vector      NA
       21 Fleet                    1 <NA>         Fmort                vector      NA
       22 Fleet                    1 <NA>         Fmort                vector      NA
       23 Fleet                    1 <NA>         Fmort                vector      NA
       24 Fleet                    1 <NA>         Fmort                vector      NA
       25 Fleet                    1 <NA>         Fmort                vector      NA
       26 Fleet                    1 <NA>         Fmort                vector      NA
       27 Fleet                    1 <NA>         Fmort                vector      NA
       28 Fleet                    1 <NA>         Fmort                vector      NA
       29 Fleet                    1 <NA>         Fmort                vector      NA
       30 Fleet                    1 <NA>         Fmort                vector      NA
       31 Fleet                    1 <NA>         Fmort                vector      NA
       32 Fleet                    1 <NA>         Fmort                vector      NA
       33 Fleet                    1 <NA>         Fmort                vector      NA
       34 Fleet                    1 <NA>         Fmort                vector      NA
       35 Fleet                    1 <NA>         Fmort                vector      NA
       36 Catchability             2 Linear       q                    vector      NA
       37 Fleet                    2 <NA>         Fmort                vector      NA
       38 Fleet                    2 <NA>         Fmort                vector      NA
       39 Fleet                    2 <NA>         Fmort                vector      NA
       40 Fleet                    2 <NA>         Fmort                vector      NA
       41 Fleet                    2 <NA>         Fmort                vector      NA
       42 Fleet                    2 <NA>         Fmort                vector      NA
       43 Fleet                    2 <NA>         Fmort                vector      NA
       44 Fleet                    2 <NA>         Fmort                vector      NA
       45 Fleet                    2 <NA>         Fmort                vector      NA
       46 Fleet                    2 <NA>         Fmort                vector      NA
       47 Fleet                    2 <NA>         Fmort                vector      NA
       48 Fleet                    2 <NA>         Fmort                vector      NA
       49 Fleet                    2 <NA>         Fmort                vector      NA
       50 Fleet                    2 <NA>         Fmort                vector      NA
       51 Fleet                    2 <NA>         Fmort                vector      NA
       52 Fleet                    2 <NA>         Fmort                vector      NA
       53 Fleet                    2 <NA>         Fmort                vector      NA
       54 Fleet                    2 <NA>         Fmort                vector      NA
       55 Fleet                    2 <NA>         Fmort                vector      NA
       56 Fleet                    2 <NA>         Fmort                vector      NA
       57 Fleet                    2 <NA>         Fmort                vector      NA
       58 Fleet                    2 <NA>         Fmort                vector      NA
       59 Fleet                    2 <NA>         Fmort                vector      NA
       60 Fleet                    2 <NA>         Fmort                vector      NA
       61 Fleet                    2 <NA>         Fmort                vector      NA
       62 Fleet                    2 <NA>         Fmort                vector      NA
       63 Fleet                    2 <NA>         Fmort                vector      NA
       64 Fleet                    2 <NA>         Fmort                vector      NA
       65 Fleet                    2 <NA>         Fmort                vector      NA
       66 Fleet                    2 <NA>         Fmort                vector      NA
       67 Recruitment              1 BevertonHolt R0                   vector      NA
       68 Recruitment              1 BevertonHolt steepness            vector      NA
       69 Recruitment              1 BevertonHolt log_devs             vector      NA
       70 Recruitment              1 BevertonHolt log_devs             vector      NA
       71 Recruitment              1 BevertonHolt log_devs             vector      NA
       72 Recruitment              1 BevertonHolt log_devs             vector      NA
       73 Recruitment              1 BevertonHolt log_devs             vector      NA
       74 Recruitment              1 BevertonHolt log_devs             vector      NA
       75 Recruitment              1 BevertonHolt log_devs             vector      NA
       76 Recruitment              1 BevertonHolt log_devs             vector      NA
       77 Recruitment              1 BevertonHolt log_devs             vector      NA
       78 Recruitment              1 BevertonHolt log_devs             vector      NA
       79 Recruitment              1 BevertonHolt log_devs             vector      NA
       80 Recruitment              1 BevertonHolt log_devs             vector      NA
       81 Recruitment              1 BevertonHolt log_devs             vector      NA
       82 Recruitment              1 BevertonHolt log_devs             vector      NA
       83 Recruitment              1 BevertonHolt log_devs             vector      NA
       84 Recruitment              1 BevertonHolt log_devs             vector      NA
       85 Recruitment              1 BevertonHolt log_devs             vector      NA
       86 Recruitment              1 BevertonHolt log_devs             vector      NA
       87 Recruitment              1 BevertonHolt log_devs             vector      NA
       88 Recruitment              1 BevertonHolt log_devs             vector      NA
       89 Recruitment              1 BevertonHolt log_devs             vector      NA
       90 Recruitment              1 BevertonHolt log_devs             vector      NA
       91 Recruitment              1 BevertonHolt log_devs             vector      NA
       92 Recruitment              1 BevertonHolt log_devs             vector      NA
       93 Recruitment              1 BevertonHolt log_devs             vector      NA
       94 Recruitment              1 BevertonHolt log_devs             vector      NA
       95 Recruitment              1 BevertonHolt log_devs             vector      NA
       96 Recruitment              1 BevertonHolt log_devs             vector      NA
       97 Recruitment              1 BevertonHolt log_devs             vector      NA
       98 Recruitment              1 BevertonHolt sd                   vector      NA
       99 Maturity                 1 Logistic     inflection_point     vector      NA
      100 Maturity                 1 Logistic     slope                vector      NA
      101 NaturalMortality         1 AgeSpecific  M                    vector      NA
      102 InitialNumbers           1 Free         init_naa             vector      NA
      103 InitialNumbers           1 Free         init_naa             vector      NA
      104 InitialNumbers           1 Free         init_naa             vector      NA
      105 InitialNumbers           1 Free         init_naa             vector      NA
      106 InitialNumbers           1 Free         init_naa             vector      NA
      107 InitialNumbers           1 Free         init_naa             vector      NA
      108 InitialNumbers           1 Free         init_naa             vector      NA
      109 InitialNumbers           1 Free         init_naa             vector      NA
      110 InitialNumbers           1 Free         init_naa             vector      NA
      111 InitialNumbers           1 Free         init_naa             vector      NA
      112 InitialNumbers           1 Free         init_naa             vector      NA
      113 InitialNumbers           1 Free         init_naa             vector      NA
      114 Population              NA <NA>         proportion_female    vector      NA
      115 Population              NA <NA>         biomass              <NA>        NA
      116 Population              NA <NA>         biomass              <NA>        NA
      117 Population              NA <NA>         biomass              <NA>        NA
      118 Population              NA <NA>         biomass              <NA>        NA
      119 Population              NA <NA>         biomass              <NA>        NA
      120 Population              NA <NA>         biomass              <NA>        NA
      121 Population              NA <NA>         biomass              <NA>        NA
      122 Population              NA <NA>         biomass              <NA>        NA
      123 Population              NA <NA>         biomass              <NA>        NA
      124 Population              NA <NA>         biomass              <NA>        NA
      125 Population              NA <NA>         biomass              <NA>        NA
      126 Population              NA <NA>         biomass              <NA>        NA
      127 Population              NA <NA>         biomass              <NA>        NA
      128 Population              NA <NA>         biomass              <NA>        NA
      129 Population              NA <NA>         biomass              <NA>        NA
      130 Population              NA <NA>         biomass              <NA>        NA
      131 Population              NA <NA>         biomass              <NA>        NA
      132 Population              NA <NA>         biomass              <NA>        NA
      133 Population              NA <NA>         biomass              <NA>        NA
      134 Population              NA <NA>         biomass              <NA>        NA
      135 Population              NA <NA>         biomass              <NA>        NA
      136 Population              NA <NA>         biomass              <NA>        NA
      137 Population              NA <NA>         biomass              <NA>        NA
      138 Population              NA <NA>         biomass              <NA>        NA
      139 Population              NA <NA>         biomass              <NA>        NA
      140 Population              NA <NA>         biomass              <NA>        NA
      141 Population              NA <NA>         biomass              <NA>        NA
      142 Population              NA <NA>         biomass              <NA>        NA
      143 Population              NA <NA>         biomass              <NA>        NA
      144 Population              NA <NA>         biomass              <NA>        NA
      145 Population              NA <NA>         biomass              <NA>        NA
      146 Population              NA <NA>         expected_recruitment <NA>        NA
      147 Population              NA <NA>         expected_recruitment <NA>        NA
      148 Population              NA <NA>         expected_recruitment <NA>        NA
      149 Population              NA <NA>         expected_recruitment <NA>        NA
      150 Population              NA <NA>         expected_recruitment <NA>        NA
      151 Population              NA <NA>         expected_recruitment <NA>        NA
      152 Population              NA <NA>         expected_recruitment <NA>        NA
      153 Population              NA <NA>         expected_recruitment <NA>        NA
      154 Population              NA <NA>         expected_recruitment <NA>        NA
      155 Population              NA <NA>         expected_recruitment <NA>        NA
      156 Population              NA <NA>         expected_recruitment <NA>        NA
      157 Population              NA <NA>         expected_recruitment <NA>        NA
      158 Population              NA <NA>         expected_recruitment <NA>        NA
      159 Population              NA <NA>         expected_recruitment <NA>        NA
      160 Population              NA <NA>         expected_recruitment <NA>        NA
      161 Population              NA <NA>         expected_recruitment <NA>        NA
      162 Population              NA <NA>         expected_recruitment <NA>        NA
      163 Population              NA <NA>         expected_recruitment <NA>        NA
      164 Population              NA <NA>         expected_recruitment <NA>        NA
      165 Population              NA <NA>         expected_recruitment <NA>        NA
      166 Population              NA <NA>         expected_recruitment <NA>        NA
      167 Population              NA <NA>         expected_recruitment <NA>        NA
      168 Population              NA <NA>         expected_recruitment <NA>        NA
      169 Population              NA <NA>         expected_recruitment <NA>        NA
      170 Population              NA <NA>         expected_recruitment <NA>        NA
      171 Population              NA <NA>         expected_recruitment <NA>        NA
      172 Population              NA <NA>         expected_recruitment <NA>        NA
      173 Population              NA <NA>         expected_recruitment <NA>        NA
      174 Population              NA <NA>         expected_recruitment <NA>        NA
      175 Population              NA <NA>         expected_recruitment <NA>        NA
      176 Population              NA <NA>         expected_recruitment <NA>        NA
      177 Population              NA <NA>         mortality_F          <NA>        NA
      178 Population              NA <NA>         mortality_F          <NA>        NA
      179 Population              NA <NA>         mortality_F          <NA>        NA
      180 Population              NA <NA>         mortality_F          <NA>        NA
      181 Population              NA <NA>         mortality_F          <NA>        NA
      182 Population              NA <NA>         mortality_F          <NA>        NA
      183 Population              NA <NA>         mortality_F          <NA>        NA
      184 Population              NA <NA>         mortality_F          <NA>        NA
      185 Population              NA <NA>         mortality_F          <NA>        NA
      186 Population              NA <NA>         mortality_F          <NA>        NA
      187 Population              NA <NA>         mortality_F          <NA>        NA
      188 Population              NA <NA>         mortality_F          <NA>        NA
      189 Population              NA <NA>         mortality_F          <NA>        NA
      190 Population              NA <NA>         mortality_F          <NA>        NA
      191 Population              NA <NA>         mortality_F          <NA>        NA
      192 Population              NA <NA>         mortality_F          <NA>        NA
      193 Population              NA <NA>         mortality_F          <NA>        NA
      194 Population              NA <NA>         mortality_F          <NA>        NA
      195 Population              NA <NA>         mortality_F          <NA>        NA
      196 Population              NA <NA>         mortality_F          <NA>        NA
      197 Population              NA <NA>         mortality_F          <NA>        NA
      198 Population              NA <NA>         mortality_F          <NA>        NA
      199 Population              NA <NA>         mortality_F          <NA>        NA
      200 Population              NA <NA>         mortality_F          <NA>        NA
      201 Population              NA <NA>         mortality_F          <NA>        NA
      202 Population              NA <NA>         mortality_F          <NA>        NA
      203 Population              NA <NA>         mortality_F          <NA>        NA
      204 Population              NA <NA>         mortality_F          <NA>        NA
      205 Population              NA <NA>         mortality_F          <NA>        NA
      206 Population              NA <NA>         mortality_F          <NA>        NA
      207 Population              NA <NA>         mortality_F          <NA>        NA
      208 Population              NA <NA>         mortality_F          <NA>        NA
      209 Population              NA <NA>         mortality_F          <NA>        NA
      210 Population              NA <NA>         mortality_F          <NA>        NA
      211 Population              NA <NA>         mortality_F          <NA>        NA
      212 Population              NA <NA>         mortality_F          <NA>        NA
      213 Population              NA <NA>         mortality_F          <NA>        NA
      214 Population              NA <NA>         mortality_F          <NA>        NA
      215 Population              NA <NA>         mortality_F          <NA>        NA
      216 Population              NA <NA>         mortality_F          <NA>        NA
      217 Population              NA <NA>         mortality_F          <NA>        NA
      218 Population              NA <NA>         mortality_F          <NA>        NA
      219 Population              NA <NA>         mortality_F          <NA>        NA
      220 Population              NA <NA>         mortality_F          <NA>        NA
      221 Population              NA <NA>         mortality_F          <NA>        NA
      222 Population              NA <NA>         mortality_F          <NA>        NA
      223 Population              NA <NA>         mortality_F          <NA>        NA
      224 Population              NA <NA>         mortality_F          <NA>        NA
      225 Population              NA <NA>         mortality_F          <NA>        NA
      226 Population              NA <NA>         mortality_F          <NA>        NA
      227 Population              NA <NA>         mortality_F          <NA>        NA
      228 Population              NA <NA>         mortality_F          <NA>        NA
      229 Population              NA <NA>         mortality_F          <NA>        NA
      230 Population              NA <NA>         mortality_F          <NA>        NA
      231 Population              NA <NA>         mortality_F          <NA>        NA
      232 Population              NA <NA>         mortality_F          <NA>        NA
      233 Population              NA <NA>         mortality_F          <NA>        NA
      234 Population              NA <NA>         mortality_F          <NA>        NA
      235 Population              NA <NA>         mortality_F          <NA>        NA
      236 Population              NA <NA>         mortality_F          <NA>        NA
      237 Population              NA <NA>         mortality_F          <NA>        NA
      238 Population              NA <NA>         mortality_F          <NA>        NA
      239 Population              NA <NA>         mortality_F          <NA>        NA
      240 Population              NA <NA>         mortality_F          <NA>        NA
      241 Population              NA <NA>         mortality_F          <NA>        NA
      242 Population              NA <NA>         mortality_F          <NA>        NA
      243 Population              NA <NA>         mortality_F          <NA>        NA
      244 Population              NA <NA>         mortality_F          <NA>        NA
      245 Population              NA <NA>         mortality_F          <NA>        NA
      246 Population              NA <NA>         mortality_F          <NA>        NA
      247 Population              NA <NA>         mortality_F          <NA>        NA
      248 Population              NA <NA>         mortality_F          <NA>        NA
      249 Population              NA <NA>         mortality_F          <NA>        NA
      250 Population              NA <NA>         mortality_F          <NA>        NA
      251 Population              NA <NA>         mortality_F          <NA>        NA
      252 Population              NA <NA>         mortality_F          <NA>        NA
      253 Population              NA <NA>         mortality_F          <NA>        NA
      254 Population              NA <NA>         mortality_F          <NA>        NA
      255 Population              NA <NA>         mortality_F          <NA>        NA
      256 Population              NA <NA>         mortality_F          <NA>        NA
      257 Population              NA <NA>         mortality_F          <NA>        NA
      258 Population              NA <NA>         mortality_F          <NA>        NA
      259 Population              NA <NA>         mortality_F          <NA>        NA
      260 Population              NA <NA>         mortality_F          <NA>        NA
      261 Population              NA <NA>         mortality_F          <NA>        NA
      262 Population              NA <NA>         mortality_F          <NA>        NA
      263 Population              NA <NA>         mortality_F          <NA>        NA
      264 Population              NA <NA>         mortality_F          <NA>        NA
      265 Population              NA <NA>         mortality_F          <NA>        NA
      266 Population              NA <NA>         mortality_F          <NA>        NA
      267 Population              NA <NA>         mortality_F          <NA>        NA
      268 Population              NA <NA>         mortality_F          <NA>        NA
      269 Population              NA <NA>         mortality_F          <NA>        NA
      270 Population              NA <NA>         mortality_F          <NA>        NA
      271 Population              NA <NA>         mortality_F          <NA>        NA
      272 Population              NA <NA>         mortality_F          <NA>        NA
      273 Population              NA <NA>         mortality_F          <NA>        NA
      274 Population              NA <NA>         mortality_F          <NA>        NA
      275 Population              NA <NA>         mortality_F          <NA>        NA
      276 Population              NA <NA>         mortality_F          <NA>        NA
      277 Population              NA <NA>         mortality_F          <NA>        NA
      278 Population              NA <NA>         mortality_F          <NA>        NA
      279 Population              NA <NA>         mortality_F          <NA>        NA
      280 Population              NA <NA>         mortality_F          <NA>        NA
      281 Population              NA <NA>         mortality_F          <NA>        NA
      282 Population              NA <NA>         mortality_F          <NA>        NA
      283 Population              NA <NA>         mortality_F          <NA>        NA
      284 Population              NA <NA>         mortality_F          <NA>        NA
      285 Population              NA <NA>         mortality_F          <NA>        NA
      286 Population              NA <NA>         mortality_F          <NA>        NA
      287 Population              NA <NA>         mortality_F          <NA>        NA
      288 Population              NA <NA>         mortality_F          <NA>        NA
      289 Population              NA <NA>         mortality_F          <NA>        NA
      290 Population              NA <NA>         mortality_F          <NA>        NA
      291 Population              NA <NA>         mortality_F          <NA>        NA
      292 Population              NA <NA>         mortality_F          <NA>        NA
      293 Population              NA <NA>         mortality_F          <NA>        NA
      294 Population              NA <NA>         mortality_F          <NA>        NA
      295 Population              NA <NA>         mortality_F          <NA>        NA
      296 Population              NA <NA>         mortality_F          <NA>        NA
      297 Population              NA <NA>         mortality_F          <NA>        NA
      298 Population              NA <NA>         mortality_F          <NA>        NA
      299 Population              NA <NA>         mortality_F          <NA>        NA
      300 Population              NA <NA>         mortality_F          <NA>        NA
      301 Population              NA <NA>         mortality_F          <NA>        NA
      302 Population              NA <NA>         mortality_F          <NA>        NA
      303 Population              NA <NA>         mortality_F          <NA>        NA
      304 Population              NA <NA>         mortality_F          <NA>        NA
      305 Population              NA <NA>         mortality_F          <NA>        NA
      306 Population              NA <NA>         mortality_F          <NA>        NA
      307 Population              NA <NA>         mortality_F          <NA>        NA
      308 Population              NA <NA>         mortality_F          <NA>        NA
      309 Population              NA <NA>         mortality_F          <NA>        NA
      310 Population              NA <NA>         mortality_F          <NA>        NA
      311 Population              NA <NA>         mortality_F          <NA>        NA
      312 Population              NA <NA>         mortality_F          <NA>        NA
      313 Population              NA <NA>         mortality_F          <NA>        NA
      314 Population              NA <NA>         mortality_F          <NA>        NA
      315 Population              NA <NA>         mortality_F          <NA>        NA
      316 Population              NA <NA>         mortality_F          <NA>        NA
      317 Population              NA <NA>         mortality_F          <NA>        NA
      318 Population              NA <NA>         mortality_F          <NA>        NA
      319 Population              NA <NA>         mortality_F          <NA>        NA
      320 Population              NA <NA>         mortality_F          <NA>        NA
          parameter_id fleet    year   age length     input observed estimation_type
                 <int> <chr>   <int> <dbl>  <dbl>     <dbl>    <dbl> <chr>
        1            1 fleet1     NA    NA     NA  2   e+ 0       NA fixed_effects
        2            2 fleet1     NA    NA     NA  1   e+ 0       NA fixed_effects
        3            3 survey1    NA    NA     NA  1.5 e+ 0       NA fixed_effects
        4            4 survey1    NA    NA     NA  2   e+ 0       NA fixed_effects
        5            5 fleet1     NA    NA     NA  1   e+ 0       NA constant
        6            6 fleet1      1    NA     NA  9.46e- 3       NA fixed_effects
        7            7 fleet1      2    NA     NA  2.73e- 2       NA fixed_effects
        8            8 fleet1      3    NA     NA  4.51e- 2       NA fixed_effects
        9            9 fleet1      4    NA     NA  6.10e- 2       NA fixed_effects
       10           10 fleet1      5    NA     NA  4.86e- 2       NA fixed_effects
       11           11 fleet1      6    NA     NA  8.74e- 2       NA fixed_effects
       12           12 fleet1      7    NA     NA  8.84e- 2       NA fixed_effects
       13           13 fleet1      8    NA     NA  1.87e- 1       NA fixed_effects
       14           14 fleet1      9    NA     NA  1.09e- 1       NA fixed_effects
       15           15 fleet1     10    NA     NA  1.33e- 1       NA fixed_effects
       16           16 fleet1     11    NA     NA  1.51e- 1       NA fixed_effects
       17           17 fleet1     12    NA     NA  1.61e- 1       NA fixed_effects
       18           18 fleet1     13    NA     NA  1.17e- 1       NA fixed_effects
       19           19 fleet1     14    NA     NA  1.69e- 1       NA fixed_effects
       20           20 fleet1     15    NA     NA  1.80e- 1       NA fixed_effects
       21           21 fleet1     16    NA     NA  1.61e- 1       NA fixed_effects
       22           22 fleet1     17    NA     NA  3.15e- 1       NA fixed_effects
       23           23 fleet1     18    NA     NA  2.57e- 1       NA fixed_effects
       24           24 fleet1     19    NA     NA  2.55e- 1       NA fixed_effects
       25           25 fleet1     20    NA     NA  2.51e- 1       NA fixed_effects
       26           26 fleet1     21    NA     NA  3.49e- 1       NA fixed_effects
       27           27 fleet1     22    NA     NA  2.54e- 1       NA fixed_effects
       28           28 fleet1     23    NA     NA  4.18e- 1       NA fixed_effects
       29           29 fleet1     24    NA     NA  3.46e- 1       NA fixed_effects
       30           30 fleet1     25    NA     NA  3.44e- 1       NA fixed_effects
       31           31 fleet1     26    NA     NA  3.14e- 1       NA fixed_effects
       32           32 fleet1     27    NA     NA  3.08e- 1       NA fixed_effects
       33           33 fleet1     28    NA     NA  4.32e- 1       NA fixed_effects
       34           34 fleet1     29    NA     NA  3.28e- 1       NA fixed_effects
       35           35 fleet1     30    NA     NA  5.00e- 1       NA fixed_effects
       36           36 survey1    NA    NA     NA  3.32e- 7       NA fixed_effects
       37           37 survey1     1    NA     NA  1.38e-87       NA constant
       38           38 survey1     2    NA     NA  1.38e-87       NA constant
       39           39 survey1     3    NA     NA  1.38e-87       NA constant
       40           40 survey1     4    NA     NA  1.38e-87       NA constant
       41           41 survey1     5    NA     NA  1.38e-87       NA constant
       42           42 survey1     6    NA     NA  1.38e-87       NA constant
       43           43 survey1     7    NA     NA  1.38e-87       NA constant
       44           44 survey1     8    NA     NA  1.38e-87       NA constant
       45           45 survey1     9    NA     NA  1.38e-87       NA constant
       46           46 survey1    10    NA     NA  1.38e-87       NA constant
       47           47 survey1    11    NA     NA  1.38e-87       NA constant
       48           48 survey1    12    NA     NA  1.38e-87       NA constant
       49           49 survey1    13    NA     NA  1.38e-87       NA constant
       50           50 survey1    14    NA     NA  1.38e-87       NA constant
       51           51 survey1    15    NA     NA  1.38e-87       NA constant
       52           52 survey1    16    NA     NA  1.38e-87       NA constant
       53           53 survey1    17    NA     NA  1.38e-87       NA constant
       54           54 survey1    18    NA     NA  1.38e-87       NA constant
       55           55 survey1    19    NA     NA  1.38e-87       NA constant
       56           56 survey1    20    NA     NA  1.38e-87       NA constant
       57           57 survey1    21    NA     NA  1.38e-87       NA constant
       58           58 survey1    22    NA     NA  1.38e-87       NA constant
       59           59 survey1    23    NA     NA  1.38e-87       NA constant
       60           60 survey1    24    NA     NA  1.38e-87       NA constant
       61           61 survey1    25    NA     NA  1.38e-87       NA constant
       62           62 survey1    26    NA     NA  1.38e-87       NA constant
       63           63 survey1    27    NA     NA  1.38e-87       NA constant
       64           64 survey1    28    NA     NA  1.38e-87       NA constant
       65           65 survey1    29    NA     NA  1.38e-87       NA constant
       66           66 survey1    30    NA     NA  1.38e-87       NA constant
       67           67 <NA>       NA    NA     NA  1   e+ 6       NA fixed_effects
       68           68 <NA>       NA    NA     NA  7.5 e- 1       NA constant
       69           69 <NA>        2    NA     NA  4.38e- 1       NA random_effects
       70           70 <NA>        3    NA     NA -1.33e- 1       NA random_effects
       71           71 <NA>        4    NA     NA -4.33e- 1       NA random_effects
       72           72 <NA>        5    NA     NA  6.49e- 1       NA random_effects
       73           73 <NA>        6    NA     NA  5.06e- 1       NA random_effects
       74           74 <NA>        7    NA     NA -6.96e- 2       NA random_effects
       75           75 <NA>        8    NA     NA  3.02e- 1       NA random_effects
       76           76 <NA>        9    NA     NA -8.26e- 2       NA random_effects
       77           77 <NA>       10    NA     NA  2.07e- 1       NA random_effects
       78           78 <NA>       11    NA     NA  1.53e- 1       NA random_effects
       79           79 <NA>       12    NA     NA -2.17e- 1       NA random_effects
       80           80 <NA>       13    NA     NA -1.33e- 1       NA random_effects
       81           81 <NA>       14    NA     NA  1.12e- 1       NA random_effects
       82           82 <NA>       15    NA     NA -1.07e- 1       NA random_effects
       83           83 <NA>       16    NA     NA  2.69e- 1       NA random_effects
       84           84 <NA>       17    NA     NA  2.41e- 1       NA random_effects
       85           85 <NA>       18    NA     NA -5.45e- 1       NA random_effects
       86           86 <NA>       19    NA     NA -2.37e- 1       NA random_effects
       87           87 <NA>       20    NA     NA -5.85e- 1       NA random_effects
       88           88 <NA>       21    NA     NA  3.01e- 1       NA random_effects
       89           89 <NA>       22    NA     NA  2.19e- 1       NA random_effects
       90           90 <NA>       23    NA     NA -2.23e- 1       NA random_effects
       91           91 <NA>       24    NA     NA -5.14e- 1       NA random_effects
       92           92 <NA>       25    NA     NA  1.57e- 1       NA random_effects
       93           93 <NA>       26    NA     NA -5.40e- 1       NA random_effects
       94           94 <NA>       27    NA     NA -1.96e- 1       NA random_effects
       95           95 <NA>       28    NA     NA  2.01e- 1       NA random_effects
       96           96 <NA>       29    NA     NA  3.72e- 1       NA random_effects
       97           97 <NA>       30    NA     NA -7.16e- 2       NA random_effects
       98           98 <NA>       NA    NA     NA  4   e- 1       NA fixed_effects
       99           99 <NA>       NA    NA     NA  2.25e+ 0       NA constant
      100          100 <NA>       NA    NA     NA  3   e+ 0       NA constant
      101          101 <NA>       NA    NA     NA  2   e- 1       NA constant
      102          102 <NA>       NA     1     NA  9.94e+ 5       NA fixed_effects
      103          103 <NA>       NA     2     NA  8.12e+ 5       NA fixed_effects
      104          104 <NA>       NA     3     NA  6.61e+ 5       NA fixed_effects
      105          105 <NA>       NA     4     NA  5.38e+ 5       NA fixed_effects
      106          106 <NA>       NA     5     NA  4.37e+ 5       NA fixed_effects
      107          107 <NA>       NA     6     NA  3.54e+ 5       NA fixed_effects
      108          108 <NA>       NA     7     NA  2.87e+ 5       NA fixed_effects
      109          109 <NA>       NA     8     NA  2.33e+ 5       NA fixed_effects
      110          110 <NA>       NA     9     NA  1.89e+ 5       NA fixed_effects
      111          111 <NA>       NA    10     NA  1.53e+ 5       NA fixed_effects
      112          112 <NA>       NA    11     NA  1.24e+ 5       NA fixed_effects
      113          113 <NA>       NA    12     NA  5.34e+ 5       NA fixed_effects
      114          114 <NA>       NA    NA     NA  5   e- 1       NA constant
      115           NA <NA>        1    NA     NA NA              NA derived_quantity
      116           NA <NA>        2    NA     NA NA              NA derived_quantity
      117           NA <NA>        3    NA     NA NA              NA derived_quantity
      118           NA <NA>        4    NA     NA NA              NA derived_quantity
      119           NA <NA>        5    NA     NA NA              NA derived_quantity
      120           NA <NA>        6    NA     NA NA              NA derived_quantity
      121           NA <NA>        7    NA     NA NA              NA derived_quantity
      122           NA <NA>        8    NA     NA NA              NA derived_quantity
      123           NA <NA>        9    NA     NA NA              NA derived_quantity
      124           NA <NA>       10    NA     NA NA              NA derived_quantity
      125           NA <NA>       11    NA     NA NA              NA derived_quantity
      126           NA <NA>       12    NA     NA NA              NA derived_quantity
      127           NA <NA>       13    NA     NA NA              NA derived_quantity
      128           NA <NA>       14    NA     NA NA              NA derived_quantity
      129           NA <NA>       15    NA     NA NA              NA derived_quantity
      130           NA <NA>       16    NA     NA NA              NA derived_quantity
      131           NA <NA>       17    NA     NA NA              NA derived_quantity
      132           NA <NA>       18    NA     NA NA              NA derived_quantity
      133           NA <NA>       19    NA     NA NA              NA derived_quantity
      134           NA <NA>       20    NA     NA NA              NA derived_quantity
      135           NA <NA>       21    NA     NA NA              NA derived_quantity
      136           NA <NA>       22    NA     NA NA              NA derived_quantity
      137           NA <NA>       23    NA     NA NA              NA derived_quantity
      138           NA <NA>       24    NA     NA NA              NA derived_quantity
      139           NA <NA>       25    NA     NA NA              NA derived_quantity
      140           NA <NA>       26    NA     NA NA              NA derived_quantity
      141           NA <NA>       27    NA     NA NA              NA derived_quantity
      142           NA <NA>       28    NA     NA NA              NA derived_quantity
      143           NA <NA>       29    NA     NA NA              NA derived_quantity
      144           NA <NA>       30    NA     NA NA              NA derived_quantity
      145           NA <NA>       31    NA     NA NA              NA derived_quantity
      146           NA <NA>        1    NA     NA NA              NA derived_quantity
      147           NA <NA>        2    NA     NA NA              NA derived_quantity
      148           NA <NA>        3    NA     NA NA              NA derived_quantity
      149           NA <NA>        4    NA     NA NA              NA derived_quantity
      150           NA <NA>        5    NA     NA NA              NA derived_quantity
      151           NA <NA>        6    NA     NA NA              NA derived_quantity
      152           NA <NA>        7    NA     NA NA              NA derived_quantity
      153           NA <NA>        8    NA     NA NA              NA derived_quantity
      154           NA <NA>        9    NA     NA NA              NA derived_quantity
      155           NA <NA>       10    NA     NA NA              NA derived_quantity
      156           NA <NA>       11    NA     NA NA              NA derived_quantity
      157           NA <NA>       12    NA     NA NA              NA derived_quantity
      158           NA <NA>       13    NA     NA NA              NA derived_quantity
      159           NA <NA>       14    NA     NA NA              NA derived_quantity
      160           NA <NA>       15    NA     NA NA              NA derived_quantity
      161           NA <NA>       16    NA     NA NA              NA derived_quantity
      162           NA <NA>       17    NA     NA NA              NA derived_quantity
      163           NA <NA>       18    NA     NA NA              NA derived_quantity
      164           NA <NA>       19    NA     NA NA              NA derived_quantity
      165           NA <NA>       20    NA     NA NA              NA derived_quantity
      166           NA <NA>       21    NA     NA NA              NA derived_quantity
      167           NA <NA>       22    NA     NA NA              NA derived_quantity
      168           NA <NA>       23    NA     NA NA              NA derived_quantity
      169           NA <NA>       24    NA     NA NA              NA derived_quantity
      170           NA <NA>       25    NA     NA NA              NA derived_quantity
      171           NA <NA>       26    NA     NA NA              NA derived_quantity
      172           NA <NA>       27    NA     NA NA              NA derived_quantity
      173           NA <NA>       28    NA     NA NA              NA derived_quantity
      174           NA <NA>       29    NA     NA NA              NA derived_quantity
      175           NA <NA>       30    NA     NA NA              NA derived_quantity
      176           NA <NA>       31    NA     NA NA              NA derived_quantity
      177           NA <NA>        1     1     NA NA              NA derived_quantity
      178           NA <NA>        1     2     NA NA              NA derived_quantity
      179           NA <NA>        1     3     NA NA              NA derived_quantity
      180           NA <NA>        1     4     NA NA              NA derived_quantity
      181           NA <NA>        1     5     NA NA              NA derived_quantity
      182           NA <NA>        1     6     NA NA              NA derived_quantity
      183           NA <NA>        1     7     NA NA              NA derived_quantity
      184           NA <NA>        1     8     NA NA              NA derived_quantity
      185           NA <NA>        1     9     NA NA              NA derived_quantity
      186           NA <NA>        1    10     NA NA              NA derived_quantity
      187           NA <NA>        1    11     NA NA              NA derived_quantity
      188           NA <NA>        1    12     NA NA              NA derived_quantity
      189           NA <NA>        2     1     NA NA              NA derived_quantity
      190           NA <NA>        2     2     NA NA              NA derived_quantity
      191           NA <NA>        2     3     NA NA              NA derived_quantity
      192           NA <NA>        2     4     NA NA              NA derived_quantity
      193           NA <NA>        2     5     NA NA              NA derived_quantity
      194           NA <NA>        2     6     NA NA              NA derived_quantity
      195           NA <NA>        2     7     NA NA              NA derived_quantity
      196           NA <NA>        2     8     NA NA              NA derived_quantity
      197           NA <NA>        2     9     NA NA              NA derived_quantity
      198           NA <NA>        2    10     NA NA              NA derived_quantity
      199           NA <NA>        2    11     NA NA              NA derived_quantity
      200           NA <NA>        2    12     NA NA              NA derived_quantity
      201           NA <NA>        3     1     NA NA              NA derived_quantity
      202           NA <NA>        3     2     NA NA              NA derived_quantity
      203           NA <NA>        3     3     NA NA              NA derived_quantity
      204           NA <NA>        3     4     NA NA              NA derived_quantity
      205           NA <NA>        3     5     NA NA              NA derived_quantity
      206           NA <NA>        3     6     NA NA              NA derived_quantity
      207           NA <NA>        3     7     NA NA              NA derived_quantity
      208           NA <NA>        3     8     NA NA              NA derived_quantity
      209           NA <NA>        3     9     NA NA              NA derived_quantity
      210           NA <NA>        3    10     NA NA              NA derived_quantity
      211           NA <NA>        3    11     NA NA              NA derived_quantity
      212           NA <NA>        3    12     NA NA              NA derived_quantity
      213           NA <NA>        4     1     NA NA              NA derived_quantity
      214           NA <NA>        4     2     NA NA              NA derived_quantity
      215           NA <NA>        4     3     NA NA              NA derived_quantity
      216           NA <NA>        4     4     NA NA              NA derived_quantity
      217           NA <NA>        4     5     NA NA              NA derived_quantity
      218           NA <NA>        4     6     NA NA              NA derived_quantity
      219           NA <NA>        4     7     NA NA              NA derived_quantity
      220           NA <NA>        4     8     NA NA              NA derived_quantity
      221           NA <NA>        4     9     NA NA              NA derived_quantity
      222           NA <NA>        4    10     NA NA              NA derived_quantity
      223           NA <NA>        4    11     NA NA              NA derived_quantity
      224           NA <NA>        4    12     NA NA              NA derived_quantity
      225           NA <NA>        5     1     NA NA              NA derived_quantity
      226           NA <NA>        5     2     NA NA              NA derived_quantity
      227           NA <NA>        5     3     NA NA              NA derived_quantity
      228           NA <NA>        5     4     NA NA              NA derived_quantity
      229           NA <NA>        5     5     NA NA              NA derived_quantity
      230           NA <NA>        5     6     NA NA              NA derived_quantity
      231           NA <NA>        5     7     NA NA              NA derived_quantity
      232           NA <NA>        5     8     NA NA              NA derived_quantity
      233           NA <NA>        5     9     NA NA              NA derived_quantity
      234           NA <NA>        5    10     NA NA              NA derived_quantity
      235           NA <NA>        5    11     NA NA              NA derived_quantity
      236           NA <NA>        5    12     NA NA              NA derived_quantity
      237           NA <NA>        6     1     NA NA              NA derived_quantity
      238           NA <NA>        6     2     NA NA              NA derived_quantity
      239           NA <NA>        6     3     NA NA              NA derived_quantity
      240           NA <NA>        6     4     NA NA              NA derived_quantity
      241           NA <NA>        6     5     NA NA              NA derived_quantity
      242           NA <NA>        6     6     NA NA              NA derived_quantity
      243           NA <NA>        6     7     NA NA              NA derived_quantity
      244           NA <NA>        6     8     NA NA              NA derived_quantity
      245           NA <NA>        6     9     NA NA              NA derived_quantity
      246           NA <NA>        6    10     NA NA              NA derived_quantity
      247           NA <NA>        6    11     NA NA              NA derived_quantity
      248           NA <NA>        6    12     NA NA              NA derived_quantity
      249           NA <NA>        7     1     NA NA              NA derived_quantity
      250           NA <NA>        7     2     NA NA              NA derived_quantity
      251           NA <NA>        7     3     NA NA              NA derived_quantity
      252           NA <NA>        7     4     NA NA              NA derived_quantity
      253           NA <NA>        7     5     NA NA              NA derived_quantity
      254           NA <NA>        7     6     NA NA              NA derived_quantity
      255           NA <NA>        7     7     NA NA              NA derived_quantity
      256           NA <NA>        7     8     NA NA              NA derived_quantity
      257           NA <NA>        7     9     NA NA              NA derived_quantity
      258           NA <NA>        7    10     NA NA              NA derived_quantity
      259           NA <NA>        7    11     NA NA              NA derived_quantity
      260           NA <NA>        7    12     NA NA              NA derived_quantity
      261           NA <NA>        8     1     NA NA              NA derived_quantity
      262           NA <NA>        8     2     NA NA              NA derived_quantity
      263           NA <NA>        8     3     NA NA              NA derived_quantity
      264           NA <NA>        8     4     NA NA              NA derived_quantity
      265           NA <NA>        8     5     NA NA              NA derived_quantity
      266           NA <NA>        8     6     NA NA              NA derived_quantity
      267           NA <NA>        8     7     NA NA              NA derived_quantity
      268           NA <NA>        8     8     NA NA              NA derived_quantity
      269           NA <NA>        8     9     NA NA              NA derived_quantity
      270           NA <NA>        8    10     NA NA              NA derived_quantity
      271           NA <NA>        8    11     NA NA              NA derived_quantity
      272           NA <NA>        8    12     NA NA              NA derived_quantity
      273           NA <NA>        9     1     NA NA              NA derived_quantity
      274           NA <NA>        9     2     NA NA              NA derived_quantity
      275           NA <NA>        9     3     NA NA              NA derived_quantity
      276           NA <NA>        9     4     NA NA              NA derived_quantity
      277           NA <NA>        9     5     NA NA              NA derived_quantity
      278           NA <NA>        9     6     NA NA              NA derived_quantity
      279           NA <NA>        9     7     NA NA              NA derived_quantity
      280           NA <NA>        9     8     NA NA              NA derived_quantity
      281           NA <NA>        9     9     NA NA              NA derived_quantity
      282           NA <NA>        9    10     NA NA              NA derived_quantity
      283           NA <NA>        9    11     NA NA              NA derived_quantity
      284           NA <NA>        9    12     NA NA              NA derived_quantity
      285           NA <NA>       10     1     NA NA              NA derived_quantity
      286           NA <NA>       10     2     NA NA              NA derived_quantity
      287           NA <NA>       10     3     NA NA              NA derived_quantity
      288           NA <NA>       10     4     NA NA              NA derived_quantity
      289           NA <NA>       10     5     NA NA              NA derived_quantity
      290           NA <NA>       10     6     NA NA              NA derived_quantity
      291           NA <NA>       10     7     NA NA              NA derived_quantity
      292           NA <NA>       10     8     NA NA              NA derived_quantity
      293           NA <NA>       10     9     NA NA              NA derived_quantity
      294           NA <NA>       10    10     NA NA              NA derived_quantity
      295           NA <NA>       10    11     NA NA              NA derived_quantity
      296           NA <NA>       10    12     NA NA              NA derived_quantity
      297           NA <NA>       11     1     NA NA              NA derived_quantity
      298           NA <NA>       11     2     NA NA              NA derived_quantity
      299           NA <NA>       11     3     NA NA              NA derived_quantity
      300           NA <NA>       11     4     NA NA              NA derived_quantity
      301           NA <NA>       11     5     NA NA              NA derived_quantity
      302           NA <NA>       11     6     NA NA              NA derived_quantity
      303           NA <NA>       11     7     NA NA              NA derived_quantity
      304           NA <NA>       11     8     NA NA              NA derived_quantity
      305           NA <NA>       11     9     NA NA              NA derived_quantity
      306           NA <NA>       11    10     NA NA              NA derived_quantity
      307           NA <NA>       11    11     NA NA              NA derived_quantity
      308           NA <NA>       11    12     NA NA              NA derived_quantity
      309           NA <NA>       12     1     NA NA              NA derived_quantity
      310           NA <NA>       12     2     NA NA              NA derived_quantity
      311           NA <NA>       12     3     NA NA              NA derived_quantity
      312           NA <NA>       12     4     NA NA              NA derived_quantity
      313           NA <NA>       12     5     NA NA              NA derived_quantity
      314           NA <NA>       12     6     NA NA              NA derived_quantity
      315           NA <NA>       12     7     NA NA              NA derived_quantity
      316           NA <NA>       12     8     NA NA              NA derived_quantity
      317           NA <NA>       12     9     NA NA              NA derived_quantity
      318           NA <NA>       12    10     NA NA              NA derived_quantity
      319           NA <NA>       12    11     NA NA              NA derived_quantity
      320           NA <NA>       12    12     NA NA              NA derived_quantity
          distribution fitted_uncertainty input_type  lpdf log_sd
          <chr>        <chr>              <chr>      <dbl>  <dbl>
        1 <NA>         <NA>               <NA>       NA    NA
        2 <NA>         <NA>               <NA>       NA    NA
        3 <NA>         <NA>               <NA>       NA    NA
        4 <NA>         <NA>               <NA>       NA    NA
        5 <NA>         <NA>               <NA>       NA    NA
        6 <NA>         <NA>               <NA>       NA    NA
        7 <NA>         <NA>               <NA>       NA    NA
        8 <NA>         <NA>               <NA>       NA    NA
        9 <NA>         <NA>               <NA>       NA    NA
       10 <NA>         <NA>               <NA>       NA    NA
       11 <NA>         <NA>               <NA>       NA    NA
       12 <NA>         <NA>               <NA>       NA    NA
       13 <NA>         <NA>               <NA>       NA    NA
       14 <NA>         <NA>               <NA>       NA    NA
       15 <NA>         <NA>               <NA>       NA    NA
       16 <NA>         <NA>               <NA>       NA    NA
       17 <NA>         <NA>               <NA>       NA    NA
       18 <NA>         <NA>               <NA>       NA    NA
       19 <NA>         <NA>               <NA>       NA    NA
       20 <NA>         <NA>               <NA>       NA    NA
       21 <NA>         <NA>               <NA>       NA    NA
       22 <NA>         <NA>               <NA>       NA    NA
       23 <NA>         <NA>               <NA>       NA    NA
       24 <NA>         <NA>               <NA>       NA    NA
       25 <NA>         <NA>               <NA>       NA    NA
       26 <NA>         <NA>               <NA>       NA    NA
       27 <NA>         <NA>               <NA>       NA    NA
       28 <NA>         <NA>               <NA>       NA    NA
       29 <NA>         <NA>               <NA>       NA    NA
       30 <NA>         <NA>               <NA>       NA    NA
       31 <NA>         <NA>               <NA>       NA    NA
       32 <NA>         <NA>               <NA>       NA    NA
       33 <NA>         <NA>               <NA>       NA    NA
       34 <NA>         <NA>               <NA>       NA    NA
       35 <NA>         <NA>               <NA>       NA    NA
       36 <NA>         <NA>               <NA>       NA    NA
       37 <NA>         <NA>               <NA>       NA    NA
       38 <NA>         <NA>               <NA>       NA    NA
       39 <NA>         <NA>               <NA>       NA    NA
       40 <NA>         <NA>               <NA>       NA    NA
       41 <NA>         <NA>               <NA>       NA    NA
       42 <NA>         <NA>               <NA>       NA    NA
       43 <NA>         <NA>               <NA>       NA    NA
       44 <NA>         <NA>               <NA>       NA    NA
       45 <NA>         <NA>               <NA>       NA    NA
       46 <NA>         <NA>               <NA>       NA    NA
       47 <NA>         <NA>               <NA>       NA    NA
       48 <NA>         <NA>               <NA>       NA    NA
       49 <NA>         <NA>               <NA>       NA    NA
       50 <NA>         <NA>               <NA>       NA    NA
       51 <NA>         <NA>               <NA>       NA    NA
       52 <NA>         <NA>               <NA>       NA    NA
       53 <NA>         <NA>               <NA>       NA    NA
       54 <NA>         <NA>               <NA>       NA    NA
       55 <NA>         <NA>               <NA>       NA    NA
       56 <NA>         <NA>               <NA>       NA    NA
       57 <NA>         <NA>               <NA>       NA    NA
       58 <NA>         <NA>               <NA>       NA    NA
       59 <NA>         <NA>               <NA>       NA    NA
       60 <NA>         <NA>               <NA>       NA    NA
       61 <NA>         <NA>               <NA>       NA    NA
       62 <NA>         <NA>               <NA>       NA    NA
       63 <NA>         <NA>               <NA>       NA    NA
       64 <NA>         <NA>               <NA>       NA    NA
       65 <NA>         <NA>               <NA>       NA    NA
       66 <NA>         <NA>               <NA>       NA    NA
       67 <NA>         <NA>               <NA>       NA    NA
       68 <NA>         <NA>               <NA>       NA    NA
       69 <NA>         <NA>               <NA>       -9.91 -0.916
       70 <NA>         <NA>               <NA>       -9.91 -0.916
       71 <NA>         <NA>               <NA>       -9.91 -0.916
       72 <NA>         <NA>               <NA>       -9.91 -0.916
       73 <NA>         <NA>               <NA>       -9.91 -0.916
       74 <NA>         <NA>               <NA>       -9.91 -0.916
       75 <NA>         <NA>               <NA>       -9.91 -0.916
       76 <NA>         <NA>               <NA>       -9.91 -0.916
       77 <NA>         <NA>               <NA>       -9.91 -0.916
       78 <NA>         <NA>               <NA>       -9.91 -0.916
       79 <NA>         <NA>               <NA>       -9.91 -0.916
       80 <NA>         <NA>               <NA>       -9.91 -0.916
       81 <NA>         <NA>               <NA>       -9.91 -0.916
       82 <NA>         <NA>               <NA>       -9.91 -0.916
       83 <NA>         <NA>               <NA>       -9.91 -0.916
       84 <NA>         <NA>               <NA>       -9.91 -0.916
       85 <NA>         <NA>               <NA>       -9.91 -0.916
       86 <NA>         <NA>               <NA>       -9.91 -0.916
       87 <NA>         <NA>               <NA>       -9.91 -0.916
       88 <NA>         <NA>               <NA>       -9.91 -0.916
       89 <NA>         <NA>               <NA>       -9.91 -0.916
       90 <NA>         <NA>               <NA>       -9.91 -0.916
       91 <NA>         <NA>               <NA>       -9.91 -0.916
       92 <NA>         <NA>               <NA>       -9.91 -0.916
       93 <NA>         <NA>               <NA>       -9.91 -0.916
       94 <NA>         <NA>               <NA>       -9.91 -0.916
       95 <NA>         <NA>               <NA>       -9.91 -0.916
       96 <NA>         <NA>               <NA>       -9.91 -0.916
       97 <NA>         <NA>               <NA>       -9.91 -0.916
       98 normal       <NA>               <NA>       NA    NA
       99 <NA>         <NA>               <NA>       NA    NA
      100 <NA>         <NA>               <NA>       NA    NA
      101 <NA>         <NA>               <NA>       NA    NA
      102 <NA>         <NA>               <NA>       NA    NA
      103 <NA>         <NA>               <NA>       NA    NA
      104 <NA>         <NA>               <NA>       NA    NA
      105 <NA>         <NA>               <NA>       NA    NA
      106 <NA>         <NA>               <NA>       NA    NA
      107 <NA>         <NA>               <NA>       NA    NA
      108 <NA>         <NA>               <NA>       NA    NA
      109 <NA>         <NA>               <NA>       NA    NA
      110 <NA>         <NA>               <NA>       NA    NA
      111 <NA>         <NA>               <NA>       NA    NA
      112 <NA>         <NA>               <NA>       NA    NA
      113 <NA>         <NA>               <NA>       NA    NA
      114 <NA>         <NA>               <NA>       NA    NA
      115 <NA>         <NA>               <NA>       NA    NA
      116 <NA>         <NA>               <NA>       NA    NA
      117 <NA>         <NA>               <NA>       NA    NA
      118 <NA>         <NA>               <NA>       NA    NA
      119 <NA>         <NA>               <NA>       NA    NA
      120 <NA>         <NA>               <NA>       NA    NA
      121 <NA>         <NA>               <NA>       NA    NA
      122 <NA>         <NA>               <NA>       NA    NA
      123 <NA>         <NA>               <NA>       NA    NA
      124 <NA>         <NA>               <NA>       NA    NA
      125 <NA>         <NA>               <NA>       NA    NA
      126 <NA>         <NA>               <NA>       NA    NA
      127 <NA>         <NA>               <NA>       NA    NA
      128 <NA>         <NA>               <NA>       NA    NA
      129 <NA>         <NA>               <NA>       NA    NA
      130 <NA>         <NA>               <NA>       NA    NA
      131 <NA>         <NA>               <NA>       NA    NA
      132 <NA>         <NA>               <NA>       NA    NA
      133 <NA>         <NA>               <NA>       NA    NA
      134 <NA>         <NA>               <NA>       NA    NA
      135 <NA>         <NA>               <NA>       NA    NA
      136 <NA>         <NA>               <NA>       NA    NA
      137 <NA>         <NA>               <NA>       NA    NA
      138 <NA>         <NA>               <NA>       NA    NA
      139 <NA>         <NA>               <NA>       NA    NA
      140 <NA>         <NA>               <NA>       NA    NA
      141 <NA>         <NA>               <NA>       NA    NA
      142 <NA>         <NA>               <NA>       NA    NA
      143 <NA>         <NA>               <NA>       NA    NA
      144 <NA>         <NA>               <NA>       NA    NA
      145 <NA>         <NA>               <NA>       NA    NA
      146 <NA>         <NA>               <NA>       NA    NA
      147 <NA>         <NA>               <NA>       NA    NA
      148 <NA>         <NA>               <NA>       NA    NA
      149 <NA>         <NA>               <NA>       NA    NA
      150 <NA>         <NA>               <NA>       NA    NA
      151 <NA>         <NA>               <NA>       NA    NA
      152 <NA>         <NA>               <NA>       NA    NA
      153 <NA>         <NA>               <NA>       NA    NA
      154 <NA>         <NA>               <NA>       NA    NA
      155 <NA>         <NA>               <NA>       NA    NA
      156 <NA>         <NA>               <NA>       NA    NA
      157 <NA>         <NA>               <NA>       NA    NA
      158 <NA>         <NA>               <NA>       NA    NA
      159 <NA>         <NA>               <NA>       NA    NA
      160 <NA>         <NA>               <NA>       NA    NA
      161 <NA>         <NA>               <NA>       NA    NA
      162 <NA>         <NA>               <NA>       NA    NA
      163 <NA>         <NA>               <NA>       NA    NA
      164 <NA>         <NA>               <NA>       NA    NA
      165 <NA>         <NA>               <NA>       NA    NA
      166 <NA>         <NA>               <NA>       NA    NA
      167 <NA>         <NA>               <NA>       NA    NA
      168 <NA>         <NA>               <NA>       NA    NA
      169 <NA>         <NA>               <NA>       NA    NA
      170 <NA>         <NA>               <NA>       NA    NA
      171 <NA>         <NA>               <NA>       NA    NA
      172 <NA>         <NA>               <NA>       NA    NA
      173 <NA>         <NA>               <NA>       NA    NA
      174 <NA>         <NA>               <NA>       NA    NA
      175 <NA>         <NA>               <NA>       NA    NA
      176 <NA>         <NA>               <NA>       NA    NA
      177 <NA>         <NA>               <NA>       NA    NA
      178 <NA>         <NA>               <NA>       NA    NA
      179 <NA>         <NA>               <NA>       NA    NA
      180 <NA>         <NA>               <NA>       NA    NA
      181 <NA>         <NA>               <NA>       NA    NA
      182 <NA>         <NA>               <NA>       NA    NA
      183 <NA>         <NA>               <NA>       NA    NA
      184 <NA>         <NA>               <NA>       NA    NA
      185 <NA>         <NA>               <NA>       NA    NA
      186 <NA>         <NA>               <NA>       NA    NA
      187 <NA>         <NA>               <NA>       NA    NA
      188 <NA>         <NA>               <NA>       NA    NA
      189 <NA>         <NA>               <NA>       NA    NA
      190 <NA>         <NA>               <NA>       NA    NA
      191 <NA>         <NA>               <NA>       NA    NA
      192 <NA>         <NA>               <NA>       NA    NA
      193 <NA>         <NA>               <NA>       NA    NA
      194 <NA>         <NA>               <NA>       NA    NA
      195 <NA>         <NA>               <NA>       NA    NA
      196 <NA>         <NA>               <NA>       NA    NA
      197 <NA>         <NA>               <NA>       NA    NA
      198 <NA>         <NA>               <NA>       NA    NA
      199 <NA>         <NA>               <NA>       NA    NA
      200 <NA>         <NA>               <NA>       NA    NA
      201 <NA>         <NA>               <NA>       NA    NA
      202 <NA>         <NA>               <NA>       NA    NA
      203 <NA>         <NA>               <NA>       NA    NA
      204 <NA>         <NA>               <NA>       NA    NA
      205 <NA>         <NA>               <NA>       NA    NA
      206 <NA>         <NA>               <NA>       NA    NA
      207 <NA>         <NA>               <NA>       NA    NA
      208 <NA>         <NA>               <NA>       NA    NA
      209 <NA>         <NA>               <NA>       NA    NA
      210 <NA>         <NA>               <NA>       NA    NA
      211 <NA>         <NA>               <NA>       NA    NA
      212 <NA>         <NA>               <NA>       NA    NA
      213 <NA>         <NA>               <NA>       NA    NA
      214 <NA>         <NA>               <NA>       NA    NA
      215 <NA>         <NA>               <NA>       NA    NA
      216 <NA>         <NA>               <NA>       NA    NA
      217 <NA>         <NA>               <NA>       NA    NA
      218 <NA>         <NA>               <NA>       NA    NA
      219 <NA>         <NA>               <NA>       NA    NA
      220 <NA>         <NA>               <NA>       NA    NA
      221 <NA>         <NA>               <NA>       NA    NA
      222 <NA>         <NA>               <NA>       NA    NA
      223 <NA>         <NA>               <NA>       NA    NA
      224 <NA>         <NA>               <NA>       NA    NA
      225 <NA>         <NA>               <NA>       NA    NA
      226 <NA>         <NA>               <NA>       NA    NA
      227 <NA>         <NA>               <NA>       NA    NA
      228 <NA>         <NA>               <NA>       NA    NA
      229 <NA>         <NA>               <NA>       NA    NA
      230 <NA>         <NA>               <NA>       NA    NA
      231 <NA>         <NA>               <NA>       NA    NA
      232 <NA>         <NA>               <NA>       NA    NA
      233 <NA>         <NA>               <NA>       NA    NA
      234 <NA>         <NA>               <NA>       NA    NA
      235 <NA>         <NA>               <NA>       NA    NA
      236 <NA>         <NA>               <NA>       NA    NA
      237 <NA>         <NA>               <NA>       NA    NA
      238 <NA>         <NA>               <NA>       NA    NA
      239 <NA>         <NA>               <NA>       NA    NA
      240 <NA>         <NA>               <NA>       NA    NA
      241 <NA>         <NA>               <NA>       NA    NA
      242 <NA>         <NA>               <NA>       NA    NA
      243 <NA>         <NA>               <NA>       NA    NA
      244 <NA>         <NA>               <NA>       NA    NA
      245 <NA>         <NA>               <NA>       NA    NA
      246 <NA>         <NA>               <NA>       NA    NA
      247 <NA>         <NA>               <NA>       NA    NA
      248 <NA>         <NA>               <NA>       NA    NA
      249 <NA>         <NA>               <NA>       NA    NA
      250 <NA>         <NA>               <NA>       NA    NA
      251 <NA>         <NA>               <NA>       NA    NA
      252 <NA>         <NA>               <NA>       NA    NA
      253 <NA>         <NA>               <NA>       NA    NA
      254 <NA>         <NA>               <NA>       NA    NA
      255 <NA>         <NA>               <NA>       NA    NA
      256 <NA>         <NA>               <NA>       NA    NA
      257 <NA>         <NA>               <NA>       NA    NA
      258 <NA>         <NA>               <NA>       NA    NA
      259 <NA>         <NA>               <NA>       NA    NA
      260 <NA>         <NA>               <NA>       NA    NA
      261 <NA>         <NA>               <NA>       NA    NA
      262 <NA>         <NA>               <NA>       NA    NA
      263 <NA>         <NA>               <NA>       NA    NA
      264 <NA>         <NA>               <NA>       NA    NA
      265 <NA>         <NA>               <NA>       NA    NA
      266 <NA>         <NA>               <NA>       NA    NA
      267 <NA>         <NA>               <NA>       NA    NA
      268 <NA>         <NA>               <NA>       NA    NA
      269 <NA>         <NA>               <NA>       NA    NA
      270 <NA>         <NA>               <NA>       NA    NA
      271 <NA>         <NA>               <NA>       NA    NA
      272 <NA>         <NA>               <NA>       NA    NA
      273 <NA>         <NA>               <NA>       NA    NA
      274 <NA>         <NA>               <NA>       NA    NA
      275 <NA>         <NA>               <NA>       NA    NA
      276 <NA>         <NA>               <NA>       NA    NA
      277 <NA>         <NA>               <NA>       NA    NA
      278 <NA>         <NA>               <NA>       NA    NA
      279 <NA>         <NA>               <NA>       NA    NA
      280 <NA>         <NA>               <NA>       NA    NA
      281 <NA>         <NA>               <NA>       NA    NA
      282 <NA>         <NA>               <NA>       NA    NA
      283 <NA>         <NA>               <NA>       NA    NA
      284 <NA>         <NA>               <NA>       NA    NA
      285 <NA>         <NA>               <NA>       NA    NA
      286 <NA>         <NA>               <NA>       NA    NA
      287 <NA>         <NA>               <NA>       NA    NA
      288 <NA>         <NA>               <NA>       NA    NA
      289 <NA>         <NA>               <NA>       NA    NA
      290 <NA>         <NA>               <NA>       NA    NA
      291 <NA>         <NA>               <NA>       NA    NA
      292 <NA>         <NA>               <NA>       NA    NA
      293 <NA>         <NA>               <NA>       NA    NA
      294 <NA>         <NA>               <NA>       NA    NA
      295 <NA>         <NA>               <NA>       NA    NA
      296 <NA>         <NA>               <NA>       NA    NA
      297 <NA>         <NA>               <NA>       NA    NA
      298 <NA>         <NA>               <NA>       NA    NA
      299 <NA>         <NA>               <NA>       NA    NA
      300 <NA>         <NA>               <NA>       NA    NA
      301 <NA>         <NA>               <NA>       NA    NA
      302 <NA>         <NA>               <NA>       NA    NA
      303 <NA>         <NA>               <NA>       NA    NA
      304 <NA>         <NA>               <NA>       NA    NA
      305 <NA>         <NA>               <NA>       NA    NA
      306 <NA>         <NA>               <NA>       NA    NA
      307 <NA>         <NA>               <NA>       NA    NA
      308 <NA>         <NA>               <NA>       NA    NA
      309 <NA>         <NA>               <NA>       NA    NA
      310 <NA>         <NA>               <NA>       NA    NA
      311 <NA>         <NA>               <NA>       NA    NA
      312 <NA>         <NA>               <NA>       NA    NA
      313 <NA>         <NA>               <NA>       NA    NA
      314 <NA>         <NA>               <NA>       NA    NA
      315 <NA>         <NA>               <NA>       NA    NA
      316 <NA>         <NA>               <NA>       NA    NA
      317 <NA>         <NA>               <NA>       NA    NA
      318 <NA>         <NA>               <NA>       NA    NA
      319 <NA>         <NA>               <NA>       NA    NA
      320 <NA>         <NA>               <NA>       NA    NA
      # i 13,288 more rows

# `get_estimates()` works with estimation run

    Code
      estimates_snapshot <- dplyr::select(estimates_big_optimized, -estimated,
        -expected, -uncertainty, -gradient, -likelihood, -log_like_cv)
      estimates_snapshot_lines <- capture.output(print(estimates_snapshot, n = 320,
        width = Inf))
      cat(trimws(estimates_snapshot_lines, which = "right"), sep = "\n")
    Output
      # A tibble: 13,608 x 19
          module_name      module_id module_type  label                type   type_id
          <chr>                <int> <chr>        <chr>                <chr>    <int>
        1 Selectivity              1 Logistic     inflection_point     vector      NA
        2 Selectivity              1 Logistic     slope                vector      NA
        3 Selectivity              2 Logistic     inflection_point     vector      NA
        4 Selectivity              2 Logistic     slope                vector      NA
        5 Catchability             1 Linear       q                    vector      NA
        6 Fleet                    1 <NA>         Fmort                vector      NA
        7 Fleet                    1 <NA>         Fmort                vector      NA
        8 Fleet                    1 <NA>         Fmort                vector      NA
        9 Fleet                    1 <NA>         Fmort                vector      NA
       10 Fleet                    1 <NA>         Fmort                vector      NA
       11 Fleet                    1 <NA>         Fmort                vector      NA
       12 Fleet                    1 <NA>         Fmort                vector      NA
       13 Fleet                    1 <NA>         Fmort                vector      NA
       14 Fleet                    1 <NA>         Fmort                vector      NA
       15 Fleet                    1 <NA>         Fmort                vector      NA
       16 Fleet                    1 <NA>         Fmort                vector      NA
       17 Fleet                    1 <NA>         Fmort                vector      NA
       18 Fleet                    1 <NA>         Fmort                vector      NA
       19 Fleet                    1 <NA>         Fmort                vector      NA
       20 Fleet                    1 <NA>         Fmort                vector      NA
       21 Fleet                    1 <NA>         Fmort                vector      NA
       22 Fleet                    1 <NA>         Fmort                vector      NA
       23 Fleet                    1 <NA>         Fmort                vector      NA
       24 Fleet                    1 <NA>         Fmort                vector      NA
       25 Fleet                    1 <NA>         Fmort                vector      NA
       26 Fleet                    1 <NA>         Fmort                vector      NA
       27 Fleet                    1 <NA>         Fmort                vector      NA
       28 Fleet                    1 <NA>         Fmort                vector      NA
       29 Fleet                    1 <NA>         Fmort                vector      NA
       30 Fleet                    1 <NA>         Fmort                vector      NA
       31 Fleet                    1 <NA>         Fmort                vector      NA
       32 Fleet                    1 <NA>         Fmort                vector      NA
       33 Fleet                    1 <NA>         Fmort                vector      NA
       34 Fleet                    1 <NA>         Fmort                vector      NA
       35 Fleet                    1 <NA>         Fmort                vector      NA
       36 Catchability             2 Linear       q                    vector      NA
       37 Fleet                    2 <NA>         Fmort                vector      NA
       38 Fleet                    2 <NA>         Fmort                vector      NA
       39 Fleet                    2 <NA>         Fmort                vector      NA
       40 Fleet                    2 <NA>         Fmort                vector      NA
       41 Fleet                    2 <NA>         Fmort                vector      NA
       42 Fleet                    2 <NA>         Fmort                vector      NA
       43 Fleet                    2 <NA>         Fmort                vector      NA
       44 Fleet                    2 <NA>         Fmort                vector      NA
       45 Fleet                    2 <NA>         Fmort                vector      NA
       46 Fleet                    2 <NA>         Fmort                vector      NA
       47 Fleet                    2 <NA>         Fmort                vector      NA
       48 Fleet                    2 <NA>         Fmort                vector      NA
       49 Fleet                    2 <NA>         Fmort                vector      NA
       50 Fleet                    2 <NA>         Fmort                vector      NA
       51 Fleet                    2 <NA>         Fmort                vector      NA
       52 Fleet                    2 <NA>         Fmort                vector      NA
       53 Fleet                    2 <NA>         Fmort                vector      NA
       54 Fleet                    2 <NA>         Fmort                vector      NA
       55 Fleet                    2 <NA>         Fmort                vector      NA
       56 Fleet                    2 <NA>         Fmort                vector      NA
       57 Fleet                    2 <NA>         Fmort                vector      NA
       58 Fleet                    2 <NA>         Fmort                vector      NA
       59 Fleet                    2 <NA>         Fmort                vector      NA
       60 Fleet                    2 <NA>         Fmort                vector      NA
       61 Fleet                    2 <NA>         Fmort                vector      NA
       62 Fleet                    2 <NA>         Fmort                vector      NA
       63 Fleet                    2 <NA>         Fmort                vector      NA
       64 Fleet                    2 <NA>         Fmort                vector      NA
       65 Fleet                    2 <NA>         Fmort                vector      NA
       66 Fleet                    2 <NA>         Fmort                vector      NA
       67 Recruitment              1 BevertonHolt R0                   vector      NA
       68 Recruitment              1 BevertonHolt steepness            vector      NA
       69 Recruitment              1 BevertonHolt log_devs             vector      NA
       70 Recruitment              1 BevertonHolt log_devs             vector      NA
       71 Recruitment              1 BevertonHolt log_devs             vector      NA
       72 Recruitment              1 BevertonHolt log_devs             vector      NA
       73 Recruitment              1 BevertonHolt log_devs             vector      NA
       74 Recruitment              1 BevertonHolt log_devs             vector      NA
       75 Recruitment              1 BevertonHolt log_devs             vector      NA
       76 Recruitment              1 BevertonHolt log_devs             vector      NA
       77 Recruitment              1 BevertonHolt log_devs             vector      NA
       78 Recruitment              1 BevertonHolt log_devs             vector      NA
       79 Recruitment              1 BevertonHolt log_devs             vector      NA
       80 Recruitment              1 BevertonHolt log_devs             vector      NA
       81 Recruitment              1 BevertonHolt log_devs             vector      NA
       82 Recruitment              1 BevertonHolt log_devs             vector      NA
       83 Recruitment              1 BevertonHolt log_devs             vector      NA
       84 Recruitment              1 BevertonHolt log_devs             vector      NA
       85 Recruitment              1 BevertonHolt log_devs             vector      NA
       86 Recruitment              1 BevertonHolt log_devs             vector      NA
       87 Recruitment              1 BevertonHolt log_devs             vector      NA
       88 Recruitment              1 BevertonHolt log_devs             vector      NA
       89 Recruitment              1 BevertonHolt log_devs             vector      NA
       90 Recruitment              1 BevertonHolt log_devs             vector      NA
       91 Recruitment              1 BevertonHolt log_devs             vector      NA
       92 Recruitment              1 BevertonHolt log_devs             vector      NA
       93 Recruitment              1 BevertonHolt log_devs             vector      NA
       94 Recruitment              1 BevertonHolt log_devs             vector      NA
       95 Recruitment              1 BevertonHolt log_devs             vector      NA
       96 Recruitment              1 BevertonHolt log_devs             vector      NA
       97 Recruitment              1 BevertonHolt log_devs             vector      NA
       98 Recruitment              1 BevertonHolt sd                   vector      NA
       99 Maturity                 1 Logistic     inflection_point     vector      NA
      100 Maturity                 1 Logistic     slope                vector      NA
      101 NaturalMortality         1 AgeSpecific  M                    vector      NA
      102 InitialNumbers           1 Free         init_naa             vector      NA
      103 InitialNumbers           1 Free         init_naa             vector      NA
      104 InitialNumbers           1 Free         init_naa             vector      NA
      105 InitialNumbers           1 Free         init_naa             vector      NA
      106 InitialNumbers           1 Free         init_naa             vector      NA
      107 InitialNumbers           1 Free         init_naa             vector      NA
      108 InitialNumbers           1 Free         init_naa             vector      NA
      109 InitialNumbers           1 Free         init_naa             vector      NA
      110 InitialNumbers           1 Free         init_naa             vector      NA
      111 InitialNumbers           1 Free         init_naa             vector      NA
      112 InitialNumbers           1 Free         init_naa             vector      NA
      113 InitialNumbers           1 Free         init_naa             vector      NA
      114 Population              NA <NA>         proportion_female    vector      NA
      115 Population              NA <NA>         biomass              <NA>        NA
      116 Population              NA <NA>         biomass              <NA>        NA
      117 Population              NA <NA>         biomass              <NA>        NA
      118 Population              NA <NA>         biomass              <NA>        NA
      119 Population              NA <NA>         biomass              <NA>        NA
      120 Population              NA <NA>         biomass              <NA>        NA
      121 Population              NA <NA>         biomass              <NA>        NA
      122 Population              NA <NA>         biomass              <NA>        NA
      123 Population              NA <NA>         biomass              <NA>        NA
      124 Population              NA <NA>         biomass              <NA>        NA
      125 Population              NA <NA>         biomass              <NA>        NA
      126 Population              NA <NA>         biomass              <NA>        NA
      127 Population              NA <NA>         biomass              <NA>        NA
      128 Population              NA <NA>         biomass              <NA>        NA
      129 Population              NA <NA>         biomass              <NA>        NA
      130 Population              NA <NA>         biomass              <NA>        NA
      131 Population              NA <NA>         biomass              <NA>        NA
      132 Population              NA <NA>         biomass              <NA>        NA
      133 Population              NA <NA>         biomass              <NA>        NA
      134 Population              NA <NA>         biomass              <NA>        NA
      135 Population              NA <NA>         biomass              <NA>        NA
      136 Population              NA <NA>         biomass              <NA>        NA
      137 Population              NA <NA>         biomass              <NA>        NA
      138 Population              NA <NA>         biomass              <NA>        NA
      139 Population              NA <NA>         biomass              <NA>        NA
      140 Population              NA <NA>         biomass              <NA>        NA
      141 Population              NA <NA>         biomass              <NA>        NA
      142 Population              NA <NA>         biomass              <NA>        NA
      143 Population              NA <NA>         biomass              <NA>        NA
      144 Population              NA <NA>         biomass              <NA>        NA
      145 Population              NA <NA>         biomass              <NA>        NA
      146 Population              NA <NA>         expected_recruitment <NA>        NA
      147 Population              NA <NA>         expected_recruitment <NA>        NA
      148 Population              NA <NA>         expected_recruitment <NA>        NA
      149 Population              NA <NA>         expected_recruitment <NA>        NA
      150 Population              NA <NA>         expected_recruitment <NA>        NA
      151 Population              NA <NA>         expected_recruitment <NA>        NA
      152 Population              NA <NA>         expected_recruitment <NA>        NA
      153 Population              NA <NA>         expected_recruitment <NA>        NA
      154 Population              NA <NA>         expected_recruitment <NA>        NA
      155 Population              NA <NA>         expected_recruitment <NA>        NA
      156 Population              NA <NA>         expected_recruitment <NA>        NA
      157 Population              NA <NA>         expected_recruitment <NA>        NA
      158 Population              NA <NA>         expected_recruitment <NA>        NA
      159 Population              NA <NA>         expected_recruitment <NA>        NA
      160 Population              NA <NA>         expected_recruitment <NA>        NA
      161 Population              NA <NA>         expected_recruitment <NA>        NA
      162 Population              NA <NA>         expected_recruitment <NA>        NA
      163 Population              NA <NA>         expected_recruitment <NA>        NA
      164 Population              NA <NA>         expected_recruitment <NA>        NA
      165 Population              NA <NA>         expected_recruitment <NA>        NA
      166 Population              NA <NA>         expected_recruitment <NA>        NA
      167 Population              NA <NA>         expected_recruitment <NA>        NA
      168 Population              NA <NA>         expected_recruitment <NA>        NA
      169 Population              NA <NA>         expected_recruitment <NA>        NA
      170 Population              NA <NA>         expected_recruitment <NA>        NA
      171 Population              NA <NA>         expected_recruitment <NA>        NA
      172 Population              NA <NA>         expected_recruitment <NA>        NA
      173 Population              NA <NA>         expected_recruitment <NA>        NA
      174 Population              NA <NA>         expected_recruitment <NA>        NA
      175 Population              NA <NA>         expected_recruitment <NA>        NA
      176 Population              NA <NA>         expected_recruitment <NA>        NA
      177 Population              NA <NA>         mortality_F          <NA>        NA
      178 Population              NA <NA>         mortality_F          <NA>        NA
      179 Population              NA <NA>         mortality_F          <NA>        NA
      180 Population              NA <NA>         mortality_F          <NA>        NA
      181 Population              NA <NA>         mortality_F          <NA>        NA
      182 Population              NA <NA>         mortality_F          <NA>        NA
      183 Population              NA <NA>         mortality_F          <NA>        NA
      184 Population              NA <NA>         mortality_F          <NA>        NA
      185 Population              NA <NA>         mortality_F          <NA>        NA
      186 Population              NA <NA>         mortality_F          <NA>        NA
      187 Population              NA <NA>         mortality_F          <NA>        NA
      188 Population              NA <NA>         mortality_F          <NA>        NA
      189 Population              NA <NA>         mortality_F          <NA>        NA
      190 Population              NA <NA>         mortality_F          <NA>        NA
      191 Population              NA <NA>         mortality_F          <NA>        NA
      192 Population              NA <NA>         mortality_F          <NA>        NA
      193 Population              NA <NA>         mortality_F          <NA>        NA
      194 Population              NA <NA>         mortality_F          <NA>        NA
      195 Population              NA <NA>         mortality_F          <NA>        NA
      196 Population              NA <NA>         mortality_F          <NA>        NA
      197 Population              NA <NA>         mortality_F          <NA>        NA
      198 Population              NA <NA>         mortality_F          <NA>        NA
      199 Population              NA <NA>         mortality_F          <NA>        NA
      200 Population              NA <NA>         mortality_F          <NA>        NA
      201 Population              NA <NA>         mortality_F          <NA>        NA
      202 Population              NA <NA>         mortality_F          <NA>        NA
      203 Population              NA <NA>         mortality_F          <NA>        NA
      204 Population              NA <NA>         mortality_F          <NA>        NA
      205 Population              NA <NA>         mortality_F          <NA>        NA
      206 Population              NA <NA>         mortality_F          <NA>        NA
      207 Population              NA <NA>         mortality_F          <NA>        NA
      208 Population              NA <NA>         mortality_F          <NA>        NA
      209 Population              NA <NA>         mortality_F          <NA>        NA
      210 Population              NA <NA>         mortality_F          <NA>        NA
      211 Population              NA <NA>         mortality_F          <NA>        NA
      212 Population              NA <NA>         mortality_F          <NA>        NA
      213 Population              NA <NA>         mortality_F          <NA>        NA
      214 Population              NA <NA>         mortality_F          <NA>        NA
      215 Population              NA <NA>         mortality_F          <NA>        NA
      216 Population              NA <NA>         mortality_F          <NA>        NA
      217 Population              NA <NA>         mortality_F          <NA>        NA
      218 Population              NA <NA>         mortality_F          <NA>        NA
      219 Population              NA <NA>         mortality_F          <NA>        NA
      220 Population              NA <NA>         mortality_F          <NA>        NA
      221 Population              NA <NA>         mortality_F          <NA>        NA
      222 Population              NA <NA>         mortality_F          <NA>        NA
      223 Population              NA <NA>         mortality_F          <NA>        NA
      224 Population              NA <NA>         mortality_F          <NA>        NA
      225 Population              NA <NA>         mortality_F          <NA>        NA
      226 Population              NA <NA>         mortality_F          <NA>        NA
      227 Population              NA <NA>         mortality_F          <NA>        NA
      228 Population              NA <NA>         mortality_F          <NA>        NA
      229 Population              NA <NA>         mortality_F          <NA>        NA
      230 Population              NA <NA>         mortality_F          <NA>        NA
      231 Population              NA <NA>         mortality_F          <NA>        NA
      232 Population              NA <NA>         mortality_F          <NA>        NA
      233 Population              NA <NA>         mortality_F          <NA>        NA
      234 Population              NA <NA>         mortality_F          <NA>        NA
      235 Population              NA <NA>         mortality_F          <NA>        NA
      236 Population              NA <NA>         mortality_F          <NA>        NA
      237 Population              NA <NA>         mortality_F          <NA>        NA
      238 Population              NA <NA>         mortality_F          <NA>        NA
      239 Population              NA <NA>         mortality_F          <NA>        NA
      240 Population              NA <NA>         mortality_F          <NA>        NA
      241 Population              NA <NA>         mortality_F          <NA>        NA
      242 Population              NA <NA>         mortality_F          <NA>        NA
      243 Population              NA <NA>         mortality_F          <NA>        NA
      244 Population              NA <NA>         mortality_F          <NA>        NA
      245 Population              NA <NA>         mortality_F          <NA>        NA
      246 Population              NA <NA>         mortality_F          <NA>        NA
      247 Population              NA <NA>         mortality_F          <NA>        NA
      248 Population              NA <NA>         mortality_F          <NA>        NA
      249 Population              NA <NA>         mortality_F          <NA>        NA
      250 Population              NA <NA>         mortality_F          <NA>        NA
      251 Population              NA <NA>         mortality_F          <NA>        NA
      252 Population              NA <NA>         mortality_F          <NA>        NA
      253 Population              NA <NA>         mortality_F          <NA>        NA
      254 Population              NA <NA>         mortality_F          <NA>        NA
      255 Population              NA <NA>         mortality_F          <NA>        NA
      256 Population              NA <NA>         mortality_F          <NA>        NA
      257 Population              NA <NA>         mortality_F          <NA>        NA
      258 Population              NA <NA>         mortality_F          <NA>        NA
      259 Population              NA <NA>         mortality_F          <NA>        NA
      260 Population              NA <NA>         mortality_F          <NA>        NA
      261 Population              NA <NA>         mortality_F          <NA>        NA
      262 Population              NA <NA>         mortality_F          <NA>        NA
      263 Population              NA <NA>         mortality_F          <NA>        NA
      264 Population              NA <NA>         mortality_F          <NA>        NA
      265 Population              NA <NA>         mortality_F          <NA>        NA
      266 Population              NA <NA>         mortality_F          <NA>        NA
      267 Population              NA <NA>         mortality_F          <NA>        NA
      268 Population              NA <NA>         mortality_F          <NA>        NA
      269 Population              NA <NA>         mortality_F          <NA>        NA
      270 Population              NA <NA>         mortality_F          <NA>        NA
      271 Population              NA <NA>         mortality_F          <NA>        NA
      272 Population              NA <NA>         mortality_F          <NA>        NA
      273 Population              NA <NA>         mortality_F          <NA>        NA
      274 Population              NA <NA>         mortality_F          <NA>        NA
      275 Population              NA <NA>         mortality_F          <NA>        NA
      276 Population              NA <NA>         mortality_F          <NA>        NA
      277 Population              NA <NA>         mortality_F          <NA>        NA
      278 Population              NA <NA>         mortality_F          <NA>        NA
      279 Population              NA <NA>         mortality_F          <NA>        NA
      280 Population              NA <NA>         mortality_F          <NA>        NA
      281 Population              NA <NA>         mortality_F          <NA>        NA
      282 Population              NA <NA>         mortality_F          <NA>        NA
      283 Population              NA <NA>         mortality_F          <NA>        NA
      284 Population              NA <NA>         mortality_F          <NA>        NA
      285 Population              NA <NA>         mortality_F          <NA>        NA
      286 Population              NA <NA>         mortality_F          <NA>        NA
      287 Population              NA <NA>         mortality_F          <NA>        NA
      288 Population              NA <NA>         mortality_F          <NA>        NA
      289 Population              NA <NA>         mortality_F          <NA>        NA
      290 Population              NA <NA>         mortality_F          <NA>        NA
      291 Population              NA <NA>         mortality_F          <NA>        NA
      292 Population              NA <NA>         mortality_F          <NA>        NA
      293 Population              NA <NA>         mortality_F          <NA>        NA
      294 Population              NA <NA>         mortality_F          <NA>        NA
      295 Population              NA <NA>         mortality_F          <NA>        NA
      296 Population              NA <NA>         mortality_F          <NA>        NA
      297 Population              NA <NA>         mortality_F          <NA>        NA
      298 Population              NA <NA>         mortality_F          <NA>        NA
      299 Population              NA <NA>         mortality_F          <NA>        NA
      300 Population              NA <NA>         mortality_F          <NA>        NA
      301 Population              NA <NA>         mortality_F          <NA>        NA
      302 Population              NA <NA>         mortality_F          <NA>        NA
      303 Population              NA <NA>         mortality_F          <NA>        NA
      304 Population              NA <NA>         mortality_F          <NA>        NA
      305 Population              NA <NA>         mortality_F          <NA>        NA
      306 Population              NA <NA>         mortality_F          <NA>        NA
      307 Population              NA <NA>         mortality_F          <NA>        NA
      308 Population              NA <NA>         mortality_F          <NA>        NA
      309 Population              NA <NA>         mortality_F          <NA>        NA
      310 Population              NA <NA>         mortality_F          <NA>        NA
      311 Population              NA <NA>         mortality_F          <NA>        NA
      312 Population              NA <NA>         mortality_F          <NA>        NA
      313 Population              NA <NA>         mortality_F          <NA>        NA
      314 Population              NA <NA>         mortality_F          <NA>        NA
      315 Population              NA <NA>         mortality_F          <NA>        NA
      316 Population              NA <NA>         mortality_F          <NA>        NA
      317 Population              NA <NA>         mortality_F          <NA>        NA
      318 Population              NA <NA>         mortality_F          <NA>        NA
      319 Population              NA <NA>         mortality_F          <NA>        NA
      320 Population              NA <NA>         mortality_F          <NA>        NA
          parameter_id fleet    year   age length     input observed estimation_type
                 <int> <chr>   <int> <dbl>  <dbl>     <dbl>    <dbl> <chr>
        1            1 fleet1     NA    NA     NA  2   e+ 0       NA fixed_effects
        2            2 fleet1     NA    NA     NA  1   e+ 0       NA fixed_effects
        3            3 survey1    NA    NA     NA  1.5 e+ 0       NA fixed_effects
        4            4 survey1    NA    NA     NA  2   e+ 0       NA fixed_effects
        5            5 fleet1     NA    NA     NA  1   e+ 0       NA constant
        6            6 fleet1      1    NA     NA  9.46e- 3       NA fixed_effects
        7            7 fleet1      2    NA     NA  2.73e- 2       NA fixed_effects
        8            8 fleet1      3    NA     NA  4.51e- 2       NA fixed_effects
        9            9 fleet1      4    NA     NA  6.10e- 2       NA fixed_effects
       10           10 fleet1      5    NA     NA  4.86e- 2       NA fixed_effects
       11           11 fleet1      6    NA     NA  8.74e- 2       NA fixed_effects
       12           12 fleet1      7    NA     NA  8.84e- 2       NA fixed_effects
       13           13 fleet1      8    NA     NA  1.87e- 1       NA fixed_effects
       14           14 fleet1      9    NA     NA  1.09e- 1       NA fixed_effects
       15           15 fleet1     10    NA     NA  1.33e- 1       NA fixed_effects
       16           16 fleet1     11    NA     NA  1.51e- 1       NA fixed_effects
       17           17 fleet1     12    NA     NA  1.61e- 1       NA fixed_effects
       18           18 fleet1     13    NA     NA  1.17e- 1       NA fixed_effects
       19           19 fleet1     14    NA     NA  1.69e- 1       NA fixed_effects
       20           20 fleet1     15    NA     NA  1.80e- 1       NA fixed_effects
       21           21 fleet1     16    NA     NA  1.61e- 1       NA fixed_effects
       22           22 fleet1     17    NA     NA  3.15e- 1       NA fixed_effects
       23           23 fleet1     18    NA     NA  2.57e- 1       NA fixed_effects
       24           24 fleet1     19    NA     NA  2.55e- 1       NA fixed_effects
       25           25 fleet1     20    NA     NA  2.51e- 1       NA fixed_effects
       26           26 fleet1     21    NA     NA  3.49e- 1       NA fixed_effects
       27           27 fleet1     22    NA     NA  2.54e- 1       NA fixed_effects
       28           28 fleet1     23    NA     NA  4.18e- 1       NA fixed_effects
       29           29 fleet1     24    NA     NA  3.46e- 1       NA fixed_effects
       30           30 fleet1     25    NA     NA  3.44e- 1       NA fixed_effects
       31           31 fleet1     26    NA     NA  3.14e- 1       NA fixed_effects
       32           32 fleet1     27    NA     NA  3.08e- 1       NA fixed_effects
       33           33 fleet1     28    NA     NA  4.32e- 1       NA fixed_effects
       34           34 fleet1     29    NA     NA  3.28e- 1       NA fixed_effects
       35           35 fleet1     30    NA     NA  5.00e- 1       NA fixed_effects
       36           36 survey1    NA    NA     NA  3.32e- 7       NA fixed_effects
       37           37 survey1     1    NA     NA  1.38e-87       NA constant
       38           38 survey1     2    NA     NA  1.38e-87       NA constant
       39           39 survey1     3    NA     NA  1.38e-87       NA constant
       40           40 survey1     4    NA     NA  1.38e-87       NA constant
       41           41 survey1     5    NA     NA  1.38e-87       NA constant
       42           42 survey1     6    NA     NA  1.38e-87       NA constant
       43           43 survey1     7    NA     NA  1.38e-87       NA constant
       44           44 survey1     8    NA     NA  1.38e-87       NA constant
       45           45 survey1     9    NA     NA  1.38e-87       NA constant
       46           46 survey1    10    NA     NA  1.38e-87       NA constant
       47           47 survey1    11    NA     NA  1.38e-87       NA constant
       48           48 survey1    12    NA     NA  1.38e-87       NA constant
       49           49 survey1    13    NA     NA  1.38e-87       NA constant
       50           50 survey1    14    NA     NA  1.38e-87       NA constant
       51           51 survey1    15    NA     NA  1.38e-87       NA constant
       52           52 survey1    16    NA     NA  1.38e-87       NA constant
       53           53 survey1    17    NA     NA  1.38e-87       NA constant
       54           54 survey1    18    NA     NA  1.38e-87       NA constant
       55           55 survey1    19    NA     NA  1.38e-87       NA constant
       56           56 survey1    20    NA     NA  1.38e-87       NA constant
       57           57 survey1    21    NA     NA  1.38e-87       NA constant
       58           58 survey1    22    NA     NA  1.38e-87       NA constant
       59           59 survey1    23    NA     NA  1.38e-87       NA constant
       60           60 survey1    24    NA     NA  1.38e-87       NA constant
       61           61 survey1    25    NA     NA  1.38e-87       NA constant
       62           62 survey1    26    NA     NA  1.38e-87       NA constant
       63           63 survey1    27    NA     NA  1.38e-87       NA constant
       64           64 survey1    28    NA     NA  1.38e-87       NA constant
       65           65 survey1    29    NA     NA  1.38e-87       NA constant
       66           66 survey1    30    NA     NA  1.38e-87       NA constant
       67           67 <NA>       NA    NA     NA  1   e+ 6       NA fixed_effects
       68           68 <NA>       NA    NA     NA  7.5 e- 1       NA constant
       69           69 <NA>        2    NA     NA  4.38e- 1       NA random_effects
       70           70 <NA>        3    NA     NA -1.33e- 1       NA random_effects
       71           71 <NA>        4    NA     NA -4.33e- 1       NA random_effects
       72           72 <NA>        5    NA     NA  6.49e- 1       NA random_effects
       73           73 <NA>        6    NA     NA  5.06e- 1       NA random_effects
       74           74 <NA>        7    NA     NA -6.96e- 2       NA random_effects
       75           75 <NA>        8    NA     NA  3.02e- 1       NA random_effects
       76           76 <NA>        9    NA     NA -8.26e- 2       NA random_effects
       77           77 <NA>       10    NA     NA  2.07e- 1       NA random_effects
       78           78 <NA>       11    NA     NA  1.53e- 1       NA random_effects
       79           79 <NA>       12    NA     NA -2.17e- 1       NA random_effects
       80           80 <NA>       13    NA     NA -1.33e- 1       NA random_effects
       81           81 <NA>       14    NA     NA  1.12e- 1       NA random_effects
       82           82 <NA>       15    NA     NA -1.07e- 1       NA random_effects
       83           83 <NA>       16    NA     NA  2.69e- 1       NA random_effects
       84           84 <NA>       17    NA     NA  2.41e- 1       NA random_effects
       85           85 <NA>       18    NA     NA -5.45e- 1       NA random_effects
       86           86 <NA>       19    NA     NA -2.37e- 1       NA random_effects
       87           87 <NA>       20    NA     NA -5.85e- 1       NA random_effects
       88           88 <NA>       21    NA     NA  3.01e- 1       NA random_effects
       89           89 <NA>       22    NA     NA  2.19e- 1       NA random_effects
       90           90 <NA>       23    NA     NA -2.23e- 1       NA random_effects
       91           91 <NA>       24    NA     NA -5.14e- 1       NA random_effects
       92           92 <NA>       25    NA     NA  1.57e- 1       NA random_effects
       93           93 <NA>       26    NA     NA -5.40e- 1       NA random_effects
       94           94 <NA>       27    NA     NA -1.96e- 1       NA random_effects
       95           95 <NA>       28    NA     NA  2.01e- 1       NA random_effects
       96           96 <NA>       29    NA     NA  3.72e- 1       NA random_effects
       97           97 <NA>       30    NA     NA -7.16e- 2       NA random_effects
       98           98 <NA>       NA    NA     NA  4   e- 1       NA fixed_effects
       99           99 <NA>       NA    NA     NA  2.25e+ 0       NA constant
      100          100 <NA>       NA    NA     NA  3   e+ 0       NA constant
      101          101 <NA>       NA    NA     NA  2   e- 1       NA constant
      102          102 <NA>       NA     1     NA  9.94e+ 5       NA fixed_effects
      103          103 <NA>       NA     2     NA  8.12e+ 5       NA fixed_effects
      104          104 <NA>       NA     3     NA  6.61e+ 5       NA fixed_effects
      105          105 <NA>       NA     4     NA  5.38e+ 5       NA fixed_effects
      106          106 <NA>       NA     5     NA  4.37e+ 5       NA fixed_effects
      107          107 <NA>       NA     6     NA  3.54e+ 5       NA fixed_effects
      108          108 <NA>       NA     7     NA  2.87e+ 5       NA fixed_effects
      109          109 <NA>       NA     8     NA  2.33e+ 5       NA fixed_effects
      110          110 <NA>       NA     9     NA  1.89e+ 5       NA fixed_effects
      111          111 <NA>       NA    10     NA  1.53e+ 5       NA fixed_effects
      112          112 <NA>       NA    11     NA  1.24e+ 5       NA fixed_effects
      113          113 <NA>       NA    12     NA  5.34e+ 5       NA fixed_effects
      114          114 <NA>       NA    NA     NA  5   e- 1       NA constant
      115           NA <NA>        1    NA     NA NA              NA derived_quantity
      116           NA <NA>        2    NA     NA NA              NA derived_quantity
      117           NA <NA>        3    NA     NA NA              NA derived_quantity
      118           NA <NA>        4    NA     NA NA              NA derived_quantity
      119           NA <NA>        5    NA     NA NA              NA derived_quantity
      120           NA <NA>        6    NA     NA NA              NA derived_quantity
      121           NA <NA>        7    NA     NA NA              NA derived_quantity
      122           NA <NA>        8    NA     NA NA              NA derived_quantity
      123           NA <NA>        9    NA     NA NA              NA derived_quantity
      124           NA <NA>       10    NA     NA NA              NA derived_quantity
      125           NA <NA>       11    NA     NA NA              NA derived_quantity
      126           NA <NA>       12    NA     NA NA              NA derived_quantity
      127           NA <NA>       13    NA     NA NA              NA derived_quantity
      128           NA <NA>       14    NA     NA NA              NA derived_quantity
      129           NA <NA>       15    NA     NA NA              NA derived_quantity
      130           NA <NA>       16    NA     NA NA              NA derived_quantity
      131           NA <NA>       17    NA     NA NA              NA derived_quantity
      132           NA <NA>       18    NA     NA NA              NA derived_quantity
      133           NA <NA>       19    NA     NA NA              NA derived_quantity
      134           NA <NA>       20    NA     NA NA              NA derived_quantity
      135           NA <NA>       21    NA     NA NA              NA derived_quantity
      136           NA <NA>       22    NA     NA NA              NA derived_quantity
      137           NA <NA>       23    NA     NA NA              NA derived_quantity
      138           NA <NA>       24    NA     NA NA              NA derived_quantity
      139           NA <NA>       25    NA     NA NA              NA derived_quantity
      140           NA <NA>       26    NA     NA NA              NA derived_quantity
      141           NA <NA>       27    NA     NA NA              NA derived_quantity
      142           NA <NA>       28    NA     NA NA              NA derived_quantity
      143           NA <NA>       29    NA     NA NA              NA derived_quantity
      144           NA <NA>       30    NA     NA NA              NA derived_quantity
      145           NA <NA>       31    NA     NA NA              NA derived_quantity
      146           NA <NA>        1    NA     NA NA              NA derived_quantity
      147           NA <NA>        2    NA     NA NA              NA derived_quantity
      148           NA <NA>        3    NA     NA NA              NA derived_quantity
      149           NA <NA>        4    NA     NA NA              NA derived_quantity
      150           NA <NA>        5    NA     NA NA              NA derived_quantity
      151           NA <NA>        6    NA     NA NA              NA derived_quantity
      152           NA <NA>        7    NA     NA NA              NA derived_quantity
      153           NA <NA>        8    NA     NA NA              NA derived_quantity
      154           NA <NA>        9    NA     NA NA              NA derived_quantity
      155           NA <NA>       10    NA     NA NA              NA derived_quantity
      156           NA <NA>       11    NA     NA NA              NA derived_quantity
      157           NA <NA>       12    NA     NA NA              NA derived_quantity
      158           NA <NA>       13    NA     NA NA              NA derived_quantity
      159           NA <NA>       14    NA     NA NA              NA derived_quantity
      160           NA <NA>       15    NA     NA NA              NA derived_quantity
      161           NA <NA>       16    NA     NA NA              NA derived_quantity
      162           NA <NA>       17    NA     NA NA              NA derived_quantity
      163           NA <NA>       18    NA     NA NA              NA derived_quantity
      164           NA <NA>       19    NA     NA NA              NA derived_quantity
      165           NA <NA>       20    NA     NA NA              NA derived_quantity
      166           NA <NA>       21    NA     NA NA              NA derived_quantity
      167           NA <NA>       22    NA     NA NA              NA derived_quantity
      168           NA <NA>       23    NA     NA NA              NA derived_quantity
      169           NA <NA>       24    NA     NA NA              NA derived_quantity
      170           NA <NA>       25    NA     NA NA              NA derived_quantity
      171           NA <NA>       26    NA     NA NA              NA derived_quantity
      172           NA <NA>       27    NA     NA NA              NA derived_quantity
      173           NA <NA>       28    NA     NA NA              NA derived_quantity
      174           NA <NA>       29    NA     NA NA              NA derived_quantity
      175           NA <NA>       30    NA     NA NA              NA derived_quantity
      176           NA <NA>       31    NA     NA NA              NA derived_quantity
      177           NA <NA>        1     1     NA NA              NA derived_quantity
      178           NA <NA>        1     2     NA NA              NA derived_quantity
      179           NA <NA>        1     3     NA NA              NA derived_quantity
      180           NA <NA>        1     4     NA NA              NA derived_quantity
      181           NA <NA>        1     5     NA NA              NA derived_quantity
      182           NA <NA>        1     6     NA NA              NA derived_quantity
      183           NA <NA>        1     7     NA NA              NA derived_quantity
      184           NA <NA>        1     8     NA NA              NA derived_quantity
      185           NA <NA>        1     9     NA NA              NA derived_quantity
      186           NA <NA>        1    10     NA NA              NA derived_quantity
      187           NA <NA>        1    11     NA NA              NA derived_quantity
      188           NA <NA>        1    12     NA NA              NA derived_quantity
      189           NA <NA>        2     1     NA NA              NA derived_quantity
      190           NA <NA>        2     2     NA NA              NA derived_quantity
      191           NA <NA>        2     3     NA NA              NA derived_quantity
      192           NA <NA>        2     4     NA NA              NA derived_quantity
      193           NA <NA>        2     5     NA NA              NA derived_quantity
      194           NA <NA>        2     6     NA NA              NA derived_quantity
      195           NA <NA>        2     7     NA NA              NA derived_quantity
      196           NA <NA>        2     8     NA NA              NA derived_quantity
      197           NA <NA>        2     9     NA NA              NA derived_quantity
      198           NA <NA>        2    10     NA NA              NA derived_quantity
      199           NA <NA>        2    11     NA NA              NA derived_quantity
      200           NA <NA>        2    12     NA NA              NA derived_quantity
      201           NA <NA>        3     1     NA NA              NA derived_quantity
      202           NA <NA>        3     2     NA NA              NA derived_quantity
      203           NA <NA>        3     3     NA NA              NA derived_quantity
      204           NA <NA>        3     4     NA NA              NA derived_quantity
      205           NA <NA>        3     5     NA NA              NA derived_quantity
      206           NA <NA>        3     6     NA NA              NA derived_quantity
      207           NA <NA>        3     7     NA NA              NA derived_quantity
      208           NA <NA>        3     8     NA NA              NA derived_quantity
      209           NA <NA>        3     9     NA NA              NA derived_quantity
      210           NA <NA>        3    10     NA NA              NA derived_quantity
      211           NA <NA>        3    11     NA NA              NA derived_quantity
      212           NA <NA>        3    12     NA NA              NA derived_quantity
      213           NA <NA>        4     1     NA NA              NA derived_quantity
      214           NA <NA>        4     2     NA NA              NA derived_quantity
      215           NA <NA>        4     3     NA NA              NA derived_quantity
      216           NA <NA>        4     4     NA NA              NA derived_quantity
      217           NA <NA>        4     5     NA NA              NA derived_quantity
      218           NA <NA>        4     6     NA NA              NA derived_quantity
      219           NA <NA>        4     7     NA NA              NA derived_quantity
      220           NA <NA>        4     8     NA NA              NA derived_quantity
      221           NA <NA>        4     9     NA NA              NA derived_quantity
      222           NA <NA>        4    10     NA NA              NA derived_quantity
      223           NA <NA>        4    11     NA NA              NA derived_quantity
      224           NA <NA>        4    12     NA NA              NA derived_quantity
      225           NA <NA>        5     1     NA NA              NA derived_quantity
      226           NA <NA>        5     2     NA NA              NA derived_quantity
      227           NA <NA>        5     3     NA NA              NA derived_quantity
      228           NA <NA>        5     4     NA NA              NA derived_quantity
      229           NA <NA>        5     5     NA NA              NA derived_quantity
      230           NA <NA>        5     6     NA NA              NA derived_quantity
      231           NA <NA>        5     7     NA NA              NA derived_quantity
      232           NA <NA>        5     8     NA NA              NA derived_quantity
      233           NA <NA>        5     9     NA NA              NA derived_quantity
      234           NA <NA>        5    10     NA NA              NA derived_quantity
      235           NA <NA>        5    11     NA NA              NA derived_quantity
      236           NA <NA>        5    12     NA NA              NA derived_quantity
      237           NA <NA>        6     1     NA NA              NA derived_quantity
      238           NA <NA>        6     2     NA NA              NA derived_quantity
      239           NA <NA>        6     3     NA NA              NA derived_quantity
      240           NA <NA>        6     4     NA NA              NA derived_quantity
      241           NA <NA>        6     5     NA NA              NA derived_quantity
      242           NA <NA>        6     6     NA NA              NA derived_quantity
      243           NA <NA>        6     7     NA NA              NA derived_quantity
      244           NA <NA>        6     8     NA NA              NA derived_quantity
      245           NA <NA>        6     9     NA NA              NA derived_quantity
      246           NA <NA>        6    10     NA NA              NA derived_quantity
      247           NA <NA>        6    11     NA NA              NA derived_quantity
      248           NA <NA>        6    12     NA NA              NA derived_quantity
      249           NA <NA>        7     1     NA NA              NA derived_quantity
      250           NA <NA>        7     2     NA NA              NA derived_quantity
      251           NA <NA>        7     3     NA NA              NA derived_quantity
      252           NA <NA>        7     4     NA NA              NA derived_quantity
      253           NA <NA>        7     5     NA NA              NA derived_quantity
      254           NA <NA>        7     6     NA NA              NA derived_quantity
      255           NA <NA>        7     7     NA NA              NA derived_quantity
      256           NA <NA>        7     8     NA NA              NA derived_quantity
      257           NA <NA>        7     9     NA NA              NA derived_quantity
      258           NA <NA>        7    10     NA NA              NA derived_quantity
      259           NA <NA>        7    11     NA NA              NA derived_quantity
      260           NA <NA>        7    12     NA NA              NA derived_quantity
      261           NA <NA>        8     1     NA NA              NA derived_quantity
      262           NA <NA>        8     2     NA NA              NA derived_quantity
      263           NA <NA>        8     3     NA NA              NA derived_quantity
      264           NA <NA>        8     4     NA NA              NA derived_quantity
      265           NA <NA>        8     5     NA NA              NA derived_quantity
      266           NA <NA>        8     6     NA NA              NA derived_quantity
      267           NA <NA>        8     7     NA NA              NA derived_quantity
      268           NA <NA>        8     8     NA NA              NA derived_quantity
      269           NA <NA>        8     9     NA NA              NA derived_quantity
      270           NA <NA>        8    10     NA NA              NA derived_quantity
      271           NA <NA>        8    11     NA NA              NA derived_quantity
      272           NA <NA>        8    12     NA NA              NA derived_quantity
      273           NA <NA>        9     1     NA NA              NA derived_quantity
      274           NA <NA>        9     2     NA NA              NA derived_quantity
      275           NA <NA>        9     3     NA NA              NA derived_quantity
      276           NA <NA>        9     4     NA NA              NA derived_quantity
      277           NA <NA>        9     5     NA NA              NA derived_quantity
      278           NA <NA>        9     6     NA NA              NA derived_quantity
      279           NA <NA>        9     7     NA NA              NA derived_quantity
      280           NA <NA>        9     8     NA NA              NA derived_quantity
      281           NA <NA>        9     9     NA NA              NA derived_quantity
      282           NA <NA>        9    10     NA NA              NA derived_quantity
      283           NA <NA>        9    11     NA NA              NA derived_quantity
      284           NA <NA>        9    12     NA NA              NA derived_quantity
      285           NA <NA>       10     1     NA NA              NA derived_quantity
      286           NA <NA>       10     2     NA NA              NA derived_quantity
      287           NA <NA>       10     3     NA NA              NA derived_quantity
      288           NA <NA>       10     4     NA NA              NA derived_quantity
      289           NA <NA>       10     5     NA NA              NA derived_quantity
      290           NA <NA>       10     6     NA NA              NA derived_quantity
      291           NA <NA>       10     7     NA NA              NA derived_quantity
      292           NA <NA>       10     8     NA NA              NA derived_quantity
      293           NA <NA>       10     9     NA NA              NA derived_quantity
      294           NA <NA>       10    10     NA NA              NA derived_quantity
      295           NA <NA>       10    11     NA NA              NA derived_quantity
      296           NA <NA>       10    12     NA NA              NA derived_quantity
      297           NA <NA>       11     1     NA NA              NA derived_quantity
      298           NA <NA>       11     2     NA NA              NA derived_quantity
      299           NA <NA>       11     3     NA NA              NA derived_quantity
      300           NA <NA>       11     4     NA NA              NA derived_quantity
      301           NA <NA>       11     5     NA NA              NA derived_quantity
      302           NA <NA>       11     6     NA NA              NA derived_quantity
      303           NA <NA>       11     7     NA NA              NA derived_quantity
      304           NA <NA>       11     8     NA NA              NA derived_quantity
      305           NA <NA>       11     9     NA NA              NA derived_quantity
      306           NA <NA>       11    10     NA NA              NA derived_quantity
      307           NA <NA>       11    11     NA NA              NA derived_quantity
      308           NA <NA>       11    12     NA NA              NA derived_quantity
      309           NA <NA>       12     1     NA NA              NA derived_quantity
      310           NA <NA>       12     2     NA NA              NA derived_quantity
      311           NA <NA>       12     3     NA NA              NA derived_quantity
      312           NA <NA>       12     4     NA NA              NA derived_quantity
      313           NA <NA>       12     5     NA NA              NA derived_quantity
      314           NA <NA>       12     6     NA NA              NA derived_quantity
      315           NA <NA>       12     7     NA NA              NA derived_quantity
      316           NA <NA>       12     8     NA NA              NA derived_quantity
      317           NA <NA>       12     9     NA NA              NA derived_quantity
      318           NA <NA>       12    10     NA NA              NA derived_quantity
      319           NA <NA>       12    11     NA NA              NA derived_quantity
      320           NA <NA>       12    12     NA NA              NA derived_quantity
          distribution fitted_uncertainty input_type  lpdf log_sd
          <chr>        <chr>              <chr>      <dbl>  <dbl>
        1 <NA>         <NA>               <NA>       NA     NA
        2 <NA>         <NA>               <NA>       NA     NA
        3 <NA>         <NA>               <NA>       NA     NA
        4 <NA>         <NA>               <NA>       NA     NA
        5 <NA>         <NA>               <NA>       NA     NA
        6 <NA>         <NA>               <NA>       NA     NA
        7 <NA>         <NA>               <NA>       NA     NA
        8 <NA>         <NA>               <NA>       NA     NA
        9 <NA>         <NA>               <NA>       NA     NA
       10 <NA>         <NA>               <NA>       NA     NA
       11 <NA>         <NA>               <NA>       NA     NA
       12 <NA>         <NA>               <NA>       NA     NA
       13 <NA>         <NA>               <NA>       NA     NA
       14 <NA>         <NA>               <NA>       NA     NA
       15 <NA>         <NA>               <NA>       NA     NA
       16 <NA>         <NA>               <NA>       NA     NA
       17 <NA>         <NA>               <NA>       NA     NA
       18 <NA>         <NA>               <NA>       NA     NA
       19 <NA>         <NA>               <NA>       NA     NA
       20 <NA>         <NA>               <NA>       NA     NA
       21 <NA>         <NA>               <NA>       NA     NA
       22 <NA>         <NA>               <NA>       NA     NA
       23 <NA>         <NA>               <NA>       NA     NA
       24 <NA>         <NA>               <NA>       NA     NA
       25 <NA>         <NA>               <NA>       NA     NA
       26 <NA>         <NA>               <NA>       NA     NA
       27 <NA>         <NA>               <NA>       NA     NA
       28 <NA>         <NA>               <NA>       NA     NA
       29 <NA>         <NA>               <NA>       NA     NA
       30 <NA>         <NA>               <NA>       NA     NA
       31 <NA>         <NA>               <NA>       NA     NA
       32 <NA>         <NA>               <NA>       NA     NA
       33 <NA>         <NA>               <NA>       NA     NA
       34 <NA>         <NA>               <NA>       NA     NA
       35 <NA>         <NA>               <NA>       NA     NA
       36 <NA>         <NA>               <NA>       NA     NA
       37 <NA>         <NA>               <NA>       NA     NA
       38 <NA>         <NA>               <NA>       NA     NA
       39 <NA>         <NA>               <NA>       NA     NA
       40 <NA>         <NA>               <NA>       NA     NA
       41 <NA>         <NA>               <NA>       NA     NA
       42 <NA>         <NA>               <NA>       NA     NA
       43 <NA>         <NA>               <NA>       NA     NA
       44 <NA>         <NA>               <NA>       NA     NA
       45 <NA>         <NA>               <NA>       NA     NA
       46 <NA>         <NA>               <NA>       NA     NA
       47 <NA>         <NA>               <NA>       NA     NA
       48 <NA>         <NA>               <NA>       NA     NA
       49 <NA>         <NA>               <NA>       NA     NA
       50 <NA>         <NA>               <NA>       NA     NA
       51 <NA>         <NA>               <NA>       NA     NA
       52 <NA>         <NA>               <NA>       NA     NA
       53 <NA>         <NA>               <NA>       NA     NA
       54 <NA>         <NA>               <NA>       NA     NA
       55 <NA>         <NA>               <NA>       NA     NA
       56 <NA>         <NA>               <NA>       NA     NA
       57 <NA>         <NA>               <NA>       NA     NA
       58 <NA>         <NA>               <NA>       NA     NA
       59 <NA>         <NA>               <NA>       NA     NA
       60 <NA>         <NA>               <NA>       NA     NA
       61 <NA>         <NA>               <NA>       NA     NA
       62 <NA>         <NA>               <NA>       NA     NA
       63 <NA>         <NA>               <NA>       NA     NA
       64 <NA>         <NA>               <NA>       NA     NA
       65 <NA>         <NA>               <NA>       NA     NA
       66 <NA>         <NA>               <NA>       NA     NA
       67 <NA>         <NA>               <NA>       NA     NA
       68 <NA>         <NA>               <NA>       NA     NA
       69 <NA>         <NA>               <NA>       -8.15  -1.13
       70 <NA>         <NA>               <NA>       -8.15  -1.13
       71 <NA>         <NA>               <NA>       -8.15  -1.13
       72 <NA>         <NA>               <NA>       -8.15  -1.13
       73 <NA>         <NA>               <NA>       -8.15  -1.13
       74 <NA>         <NA>               <NA>       -8.15  -1.13
       75 <NA>         <NA>               <NA>       -8.15  -1.13
       76 <NA>         <NA>               <NA>       -8.15  -1.13
       77 <NA>         <NA>               <NA>       -8.15  -1.13
       78 <NA>         <NA>               <NA>       -8.15  -1.13
       79 <NA>         <NA>               <NA>       -8.15  -1.13
       80 <NA>         <NA>               <NA>       -8.15  -1.13
       81 <NA>         <NA>               <NA>       -8.15  -1.13
       82 <NA>         <NA>               <NA>       -8.15  -1.13
       83 <NA>         <NA>               <NA>       -8.15  -1.13
       84 <NA>         <NA>               <NA>       -8.15  -1.13
       85 <NA>         <NA>               <NA>       -8.15  -1.13
       86 <NA>         <NA>               <NA>       -8.15  -1.13
       87 <NA>         <NA>               <NA>       -8.15  -1.13
       88 <NA>         <NA>               <NA>       -8.15  -1.13
       89 <NA>         <NA>               <NA>       -8.15  -1.13
       90 <NA>         <NA>               <NA>       -8.15  -1.13
       91 <NA>         <NA>               <NA>       -8.15  -1.13
       92 <NA>         <NA>               <NA>       -8.15  -1.13
       93 <NA>         <NA>               <NA>       -8.15  -1.13
       94 <NA>         <NA>               <NA>       -8.15  -1.13
       95 <NA>         <NA>               <NA>       -8.15  -1.13
       96 <NA>         <NA>               <NA>       -8.15  -1.13
       97 <NA>         <NA>               <NA>       -8.15  -1.13
       98 normal       <NA>               <NA>       NA     NA
       99 <NA>         <NA>               <NA>       NA     NA
      100 <NA>         <NA>               <NA>       NA     NA
      101 <NA>         <NA>               <NA>       NA     NA
      102 <NA>         <NA>               <NA>       NA     NA
      103 <NA>         <NA>               <NA>       NA     NA
      104 <NA>         <NA>               <NA>       NA     NA
      105 <NA>         <NA>               <NA>       NA     NA
      106 <NA>         <NA>               <NA>       NA     NA
      107 <NA>         <NA>               <NA>       NA     NA
      108 <NA>         <NA>               <NA>       NA     NA
      109 <NA>         <NA>               <NA>       NA     NA
      110 <NA>         <NA>               <NA>       NA     NA
      111 <NA>         <NA>               <NA>       NA     NA
      112 <NA>         <NA>               <NA>       NA     NA
      113 <NA>         <NA>               <NA>       NA     NA
      114 <NA>         <NA>               <NA>       NA     NA
      115 <NA>         <NA>               <NA>       NA     NA
      116 <NA>         <NA>               <NA>       NA     NA
      117 <NA>         <NA>               <NA>       NA     NA
      118 <NA>         <NA>               <NA>       NA     NA
      119 <NA>         <NA>               <NA>       NA     NA
      120 <NA>         <NA>               <NA>       NA     NA
      121 <NA>         <NA>               <NA>       NA     NA
      122 <NA>         <NA>               <NA>       NA     NA
      123 <NA>         <NA>               <NA>       NA     NA
      124 <NA>         <NA>               <NA>       NA     NA
      125 <NA>         <NA>               <NA>       NA     NA
      126 <NA>         <NA>               <NA>       NA     NA
      127 <NA>         <NA>               <NA>       NA     NA
      128 <NA>         <NA>               <NA>       NA     NA
      129 <NA>         <NA>               <NA>       NA     NA
      130 <NA>         <NA>               <NA>       NA     NA
      131 <NA>         <NA>               <NA>       NA     NA
      132 <NA>         <NA>               <NA>       NA     NA
      133 <NA>         <NA>               <NA>       NA     NA
      134 <NA>         <NA>               <NA>       NA     NA
      135 <NA>         <NA>               <NA>       NA     NA
      136 <NA>         <NA>               <NA>       NA     NA
      137 <NA>         <NA>               <NA>       NA     NA
      138 <NA>         <NA>               <NA>       NA     NA
      139 <NA>         <NA>               <NA>       NA     NA
      140 <NA>         <NA>               <NA>       NA     NA
      141 <NA>         <NA>               <NA>       NA     NA
      142 <NA>         <NA>               <NA>       NA     NA
      143 <NA>         <NA>               <NA>       NA     NA
      144 <NA>         <NA>               <NA>       NA     NA
      145 <NA>         <NA>               <NA>       NA     NA
      146 <NA>         <NA>               <NA>       NA     NA
      147 <NA>         <NA>               <NA>       NA     NA
      148 <NA>         <NA>               <NA>       NA     NA
      149 <NA>         <NA>               <NA>       NA     NA
      150 <NA>         <NA>               <NA>       NA     NA
      151 <NA>         <NA>               <NA>       NA     NA
      152 <NA>         <NA>               <NA>       NA     NA
      153 <NA>         <NA>               <NA>       NA     NA
      154 <NA>         <NA>               <NA>       NA     NA
      155 <NA>         <NA>               <NA>       NA     NA
      156 <NA>         <NA>               <NA>       NA     NA
      157 <NA>         <NA>               <NA>       NA     NA
      158 <NA>         <NA>               <NA>       NA     NA
      159 <NA>         <NA>               <NA>       NA     NA
      160 <NA>         <NA>               <NA>       NA     NA
      161 <NA>         <NA>               <NA>       NA     NA
      162 <NA>         <NA>               <NA>       NA     NA
      163 <NA>         <NA>               <NA>       NA     NA
      164 <NA>         <NA>               <NA>       NA     NA
      165 <NA>         <NA>               <NA>       NA     NA
      166 <NA>         <NA>               <NA>       NA     NA
      167 <NA>         <NA>               <NA>       NA     NA
      168 <NA>         <NA>               <NA>       NA     NA
      169 <NA>         <NA>               <NA>       NA     NA
      170 <NA>         <NA>               <NA>       NA     NA
      171 <NA>         <NA>               <NA>       NA     NA
      172 <NA>         <NA>               <NA>       NA     NA
      173 <NA>         <NA>               <NA>       NA     NA
      174 <NA>         <NA>               <NA>       NA     NA
      175 <NA>         <NA>               <NA>       NA     NA
      176 <NA>         <NA>               <NA>       NA     NA
      177 <NA>         <NA>               <NA>       NA     NA
      178 <NA>         <NA>               <NA>       NA     NA
      179 <NA>         <NA>               <NA>       NA     NA
      180 <NA>         <NA>               <NA>       NA     NA
      181 <NA>         <NA>               <NA>       NA     NA
      182 <NA>         <NA>               <NA>       NA     NA
      183 <NA>         <NA>               <NA>       NA     NA
      184 <NA>         <NA>               <NA>       NA     NA
      185 <NA>         <NA>               <NA>       NA     NA
      186 <NA>         <NA>               <NA>       NA     NA
      187 <NA>         <NA>               <NA>       NA     NA
      188 <NA>         <NA>               <NA>       NA     NA
      189 <NA>         <NA>               <NA>       NA     NA
      190 <NA>         <NA>               <NA>       NA     NA
      191 <NA>         <NA>               <NA>       NA     NA
      192 <NA>         <NA>               <NA>       NA     NA
      193 <NA>         <NA>               <NA>       NA     NA
      194 <NA>         <NA>               <NA>       NA     NA
      195 <NA>         <NA>               <NA>       NA     NA
      196 <NA>         <NA>               <NA>       NA     NA
      197 <NA>         <NA>               <NA>       NA     NA
      198 <NA>         <NA>               <NA>       NA     NA
      199 <NA>         <NA>               <NA>       NA     NA
      200 <NA>         <NA>               <NA>       NA     NA
      201 <NA>         <NA>               <NA>       NA     NA
      202 <NA>         <NA>               <NA>       NA     NA
      203 <NA>         <NA>               <NA>       NA     NA
      204 <NA>         <NA>               <NA>       NA     NA
      205 <NA>         <NA>               <NA>       NA     NA
      206 <NA>         <NA>               <NA>       NA     NA
      207 <NA>         <NA>               <NA>       NA     NA
      208 <NA>         <NA>               <NA>       NA     NA
      209 <NA>         <NA>               <NA>       NA     NA
      210 <NA>         <NA>               <NA>       NA     NA
      211 <NA>         <NA>               <NA>       NA     NA
      212 <NA>         <NA>               <NA>       NA     NA
      213 <NA>         <NA>               <NA>       NA     NA
      214 <NA>         <NA>               <NA>       NA     NA
      215 <NA>         <NA>               <NA>       NA     NA
      216 <NA>         <NA>               <NA>       NA     NA
      217 <NA>         <NA>               <NA>       NA     NA
      218 <NA>         <NA>               <NA>       NA     NA
      219 <NA>         <NA>               <NA>       NA     NA
      220 <NA>         <NA>               <NA>       NA     NA
      221 <NA>         <NA>               <NA>       NA     NA
      222 <NA>         <NA>               <NA>       NA     NA
      223 <NA>         <NA>               <NA>       NA     NA
      224 <NA>         <NA>               <NA>       NA     NA
      225 <NA>         <NA>               <NA>       NA     NA
      226 <NA>         <NA>               <NA>       NA     NA
      227 <NA>         <NA>               <NA>       NA     NA
      228 <NA>         <NA>               <NA>       NA     NA
      229 <NA>         <NA>               <NA>       NA     NA
      230 <NA>         <NA>               <NA>       NA     NA
      231 <NA>         <NA>               <NA>       NA     NA
      232 <NA>         <NA>               <NA>       NA     NA
      233 <NA>         <NA>               <NA>       NA     NA
      234 <NA>         <NA>               <NA>       NA     NA
      235 <NA>         <NA>               <NA>       NA     NA
      236 <NA>         <NA>               <NA>       NA     NA
      237 <NA>         <NA>               <NA>       NA     NA
      238 <NA>         <NA>               <NA>       NA     NA
      239 <NA>         <NA>               <NA>       NA     NA
      240 <NA>         <NA>               <NA>       NA     NA
      241 <NA>         <NA>               <NA>       NA     NA
      242 <NA>         <NA>               <NA>       NA     NA
      243 <NA>         <NA>               <NA>       NA     NA
      244 <NA>         <NA>               <NA>       NA     NA
      245 <NA>         <NA>               <NA>       NA     NA
      246 <NA>         <NA>               <NA>       NA     NA
      247 <NA>         <NA>               <NA>       NA     NA
      248 <NA>         <NA>               <NA>       NA     NA
      249 <NA>         <NA>               <NA>       NA     NA
      250 <NA>         <NA>               <NA>       NA     NA
      251 <NA>         <NA>               <NA>       NA     NA
      252 <NA>         <NA>               <NA>       NA     NA
      253 <NA>         <NA>               <NA>       NA     NA
      254 <NA>         <NA>               <NA>       NA     NA
      255 <NA>         <NA>               <NA>       NA     NA
      256 <NA>         <NA>               <NA>       NA     NA
      257 <NA>         <NA>               <NA>       NA     NA
      258 <NA>         <NA>               <NA>       NA     NA
      259 <NA>         <NA>               <NA>       NA     NA
      260 <NA>         <NA>               <NA>       NA     NA
      261 <NA>         <NA>               <NA>       NA     NA
      262 <NA>         <NA>               <NA>       NA     NA
      263 <NA>         <NA>               <NA>       NA     NA
      264 <NA>         <NA>               <NA>       NA     NA
      265 <NA>         <NA>               <NA>       NA     NA
      266 <NA>         <NA>               <NA>       NA     NA
      267 <NA>         <NA>               <NA>       NA     NA
      268 <NA>         <NA>               <NA>       NA     NA
      269 <NA>         <NA>               <NA>       NA     NA
      270 <NA>         <NA>               <NA>       NA     NA
      271 <NA>         <NA>               <NA>       NA     NA
      272 <NA>         <NA>               <NA>       NA     NA
      273 <NA>         <NA>               <NA>       NA     NA
      274 <NA>         <NA>               <NA>       NA     NA
      275 <NA>         <NA>               <NA>       NA     NA
      276 <NA>         <NA>               <NA>       NA     NA
      277 <NA>         <NA>               <NA>       NA     NA
      278 <NA>         <NA>               <NA>       NA     NA
      279 <NA>         <NA>               <NA>       NA     NA
      280 <NA>         <NA>               <NA>       NA     NA
      281 <NA>         <NA>               <NA>       NA     NA
      282 <NA>         <NA>               <NA>       NA     NA
      283 <NA>         <NA>               <NA>       NA     NA
      284 <NA>         <NA>               <NA>       NA     NA
      285 <NA>         <NA>               <NA>       NA     NA
      286 <NA>         <NA>               <NA>       NA     NA
      287 <NA>         <NA>               <NA>       NA     NA
      288 <NA>         <NA>               <NA>       NA     NA
      289 <NA>         <NA>               <NA>       NA     NA
      290 <NA>         <NA>               <NA>       NA     NA
      291 <NA>         <NA>               <NA>       NA     NA
      292 <NA>         <NA>               <NA>       NA     NA
      293 <NA>         <NA>               <NA>       NA     NA
      294 <NA>         <NA>               <NA>       NA     NA
      295 <NA>         <NA>               <NA>       NA     NA
      296 <NA>         <NA>               <NA>       NA     NA
      297 <NA>         <NA>               <NA>       NA     NA
      298 <NA>         <NA>               <NA>       NA     NA
      299 <NA>         <NA>               <NA>       NA     NA
      300 <NA>         <NA>               <NA>       NA     NA
      301 <NA>         <NA>               <NA>       NA     NA
      302 <NA>         <NA>               <NA>       NA     NA
      303 <NA>         <NA>               <NA>       NA     NA
      304 <NA>         <NA>               <NA>       NA     NA
      305 <NA>         <NA>               <NA>       NA     NA
      306 <NA>         <NA>               <NA>       NA     NA
      307 <NA>         <NA>               <NA>       NA     NA
      308 <NA>         <NA>               <NA>       NA     NA
      309 <NA>         <NA>               <NA>       NA     NA
      310 <NA>         <NA>               <NA>       NA     NA
      311 <NA>         <NA>               <NA>       NA     NA
      312 <NA>         <NA>               <NA>       NA     NA
      313 <NA>         <NA>               <NA>       NA     NA
      314 <NA>         <NA>               <NA>       NA     NA
      315 <NA>         <NA>               <NA>       NA     NA
      316 <NA>         <NA>               <NA>       NA     NA
      317 <NA>         <NA>               <NA>       NA     NA
      318 <NA>         <NA>               <NA>       NA     NA
      319 <NA>         <NA>               <NA>       NA     NA
      320 <NA>         <NA>               <NA>       NA     NA
      # i 13,288 more rows

