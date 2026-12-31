# `get_estimates()` works with deterministic run

    Code
      estimates_snapshot <- dplyr::select(FIMS:::estimates_big_unoptimized,
      -estimated, -expected, -uncertainty, -gradient, -likelihood, -log_like_cv)
      estimates_snapshot_lines <- capture.output(print(estimates_snapshot, n = 320,
        width = Inf))
      cat(trimws(estimates_snapshot_lines, which = "right"), sep = "\n")
    Output
      # A tibble: 13,609 x 20
          module           module_id form         label                type   type_id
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
       36 Fleet                    1 <NA>         Fmort_multiplier     vector      NA
       37 Catchability             2 Linear       q                    vector      NA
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
       67 Fleet                    2 <NA>         Fmort                vector      NA
       68 Recruitment              1 BevertonHolt R0                   vector      NA
       69 Recruitment              1 BevertonHolt steepness            vector      NA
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
       98 Recruitment              1 BevertonHolt log_devs             vector      NA
       99 Recruitment              1 BevertonHolt sd                   vector      NA
      100 Maturity                 1 Logistic     inflection_point     vector      NA
      101 Maturity                 1 Logistic     slope                vector      NA
      102 NaturalMortality         1 AgeSpecific  M                    vector      NA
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
      114 InitialNumbers           1 Free         init_naa             vector      NA
      115 Population              NA <NA>         proportion_female    vector      NA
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
      146 Population              NA <NA>         biomass              <NA>        NA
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
      177 Population              NA <NA>         expected_recruitment <NA>        NA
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
          parameter_id fleet   population  year   age length     input observed
                 <int> <chr>   <chr>      <int> <dbl>  <dbl>     <dbl>    <dbl>
        1            1 fleet1  population    NA    NA     NA  2   e+ 0       NA
        2            2 fleet1  population    NA    NA     NA  1   e+ 0       NA
        3            3 survey1 population    NA    NA     NA  1.5 e+ 0       NA
        4            4 survey1 population    NA    NA     NA  2   e+ 0       NA
        5            5 fleet1  population    NA    NA     NA  1   e+ 0       NA
        6            6 fleet1  population     1    NA     NA  9.46e- 3       NA
        7            7 fleet1  population     2    NA     NA  2.73e- 2       NA
        8            8 fleet1  population     3    NA     NA  4.51e- 2       NA
        9            9 fleet1  population     4    NA     NA  6.10e- 2       NA
       10           10 fleet1  population     5    NA     NA  4.86e- 2       NA
       11           11 fleet1  population     6    NA     NA  8.74e- 2       NA
       12           12 fleet1  population     7    NA     NA  8.84e- 2       NA
       13           13 fleet1  population     8    NA     NA  1.87e- 1       NA
       14           14 fleet1  population     9    NA     NA  1.09e- 1       NA
       15           15 fleet1  population    10    NA     NA  1.33e- 1       NA
       16           16 fleet1  population    11    NA     NA  1.51e- 1       NA
       17           17 fleet1  population    12    NA     NA  1.61e- 1       NA
       18           18 fleet1  population    13    NA     NA  1.17e- 1       NA
       19           19 fleet1  population    14    NA     NA  1.69e- 1       NA
       20           20 fleet1  population    15    NA     NA  1.80e- 1       NA
       21           21 fleet1  population    16    NA     NA  1.61e- 1       NA
       22           22 fleet1  population    17    NA     NA  3.15e- 1       NA
       23           23 fleet1  population    18    NA     NA  2.57e- 1       NA
       24           24 fleet1  population    19    NA     NA  2.55e- 1       NA
       25           25 fleet1  population    20    NA     NA  2.51e- 1       NA
       26           26 fleet1  population    21    NA     NA  3.49e- 1       NA
       27           27 fleet1  population    22    NA     NA  2.54e- 1       NA
       28           28 fleet1  population    23    NA     NA  4.18e- 1       NA
       29           29 fleet1  population    24    NA     NA  3.46e- 1       NA
       30           30 fleet1  population    25    NA     NA  3.44e- 1       NA
       31           31 fleet1  population    26    NA     NA  3.14e- 1       NA
       32           32 fleet1  population    27    NA     NA  3.08e- 1       NA
       33           33 fleet1  population    28    NA     NA  4.32e- 1       NA
       34           34 fleet1  population    29    NA     NA  3.28e- 1       NA
       35           35 fleet1  population    30    NA     NA  5.00e- 1       NA
       36           36 fleet1  population    NA    NA     NA  1   e+ 0       NA
       37           37 survey1 population    NA    NA     NA  3.32e- 7       NA
       38           38 survey1 population     1    NA     NA  1.38e-87       NA
       39           39 survey1 population     2    NA     NA  1.38e-87       NA
       40           40 survey1 population     3    NA     NA  1.38e-87       NA
       41           41 survey1 population     4    NA     NA  1.38e-87       NA
       42           42 survey1 population     5    NA     NA  1.38e-87       NA
       43           43 survey1 population     6    NA     NA  1.38e-87       NA
       44           44 survey1 population     7    NA     NA  1.38e-87       NA
       45           45 survey1 population     8    NA     NA  1.38e-87       NA
       46           46 survey1 population     9    NA     NA  1.38e-87       NA
       47           47 survey1 population    10    NA     NA  1.38e-87       NA
       48           48 survey1 population    11    NA     NA  1.38e-87       NA
       49           49 survey1 population    12    NA     NA  1.38e-87       NA
       50           50 survey1 population    13    NA     NA  1.38e-87       NA
       51           51 survey1 population    14    NA     NA  1.38e-87       NA
       52           52 survey1 population    15    NA     NA  1.38e-87       NA
       53           53 survey1 population    16    NA     NA  1.38e-87       NA
       54           54 survey1 population    17    NA     NA  1.38e-87       NA
       55           55 survey1 population    18    NA     NA  1.38e-87       NA
       56           56 survey1 population    19    NA     NA  1.38e-87       NA
       57           57 survey1 population    20    NA     NA  1.38e-87       NA
       58           58 survey1 population    21    NA     NA  1.38e-87       NA
       59           59 survey1 population    22    NA     NA  1.38e-87       NA
       60           60 survey1 population    23    NA     NA  1.38e-87       NA
       61           61 survey1 population    24    NA     NA  1.38e-87       NA
       62           62 survey1 population    25    NA     NA  1.38e-87       NA
       63           63 survey1 population    26    NA     NA  1.38e-87       NA
       64           64 survey1 population    27    NA     NA  1.38e-87       NA
       65           65 survey1 population    28    NA     NA  1.38e-87       NA
       66           66 survey1 population    29    NA     NA  1.38e-87       NA
       67           67 survey1 population    30    NA     NA  1.38e-87       NA
       68           68 <NA>    population    NA    NA     NA  1   e+ 6       NA
       69           69 <NA>    population    NA    NA     NA  7.5 e- 1       NA
       70           70 <NA>    population     2    NA     NA  4.38e- 1       NA
       71           71 <NA>    population     3    NA     NA -1.33e- 1       NA
       72           72 <NA>    population     4    NA     NA -4.33e- 1       NA
       73           73 <NA>    population     5    NA     NA  6.49e- 1       NA
       74           74 <NA>    population     6    NA     NA  5.06e- 1       NA
       75           75 <NA>    population     7    NA     NA -6.96e- 2       NA
       76           76 <NA>    population     8    NA     NA  3.02e- 1       NA
       77           77 <NA>    population     9    NA     NA -8.26e- 2       NA
       78           78 <NA>    population    10    NA     NA  2.07e- 1       NA
       79           79 <NA>    population    11    NA     NA  1.53e- 1       NA
       80           80 <NA>    population    12    NA     NA -2.17e- 1       NA
       81           81 <NA>    population    13    NA     NA -1.33e- 1       NA
       82           82 <NA>    population    14    NA     NA  1.12e- 1       NA
       83           83 <NA>    population    15    NA     NA -1.07e- 1       NA
       84           84 <NA>    population    16    NA     NA  2.69e- 1       NA
       85           85 <NA>    population    17    NA     NA  2.41e- 1       NA
       86           86 <NA>    population    18    NA     NA -5.45e- 1       NA
       87           87 <NA>    population    19    NA     NA -2.37e- 1       NA
       88           88 <NA>    population    20    NA     NA -5.85e- 1       NA
       89           89 <NA>    population    21    NA     NA  3.01e- 1       NA
       90           90 <NA>    population    22    NA     NA  2.19e- 1       NA
       91           91 <NA>    population    23    NA     NA -2.23e- 1       NA
       92           92 <NA>    population    24    NA     NA -5.14e- 1       NA
       93           93 <NA>    population    25    NA     NA  1.57e- 1       NA
       94           94 <NA>    population    26    NA     NA -5.40e- 1       NA
       95           95 <NA>    population    27    NA     NA -1.96e- 1       NA
       96           96 <NA>    population    28    NA     NA  2.01e- 1       NA
       97           97 <NA>    population    29    NA     NA  3.72e- 1       NA
       98           98 <NA>    population    30    NA     NA -7.16e- 2       NA
       99           99 <NA>    population    NA    NA     NA  4   e- 1       NA
      100          100 <NA>    population    NA    NA     NA  2.25e+ 0       NA
      101          101 <NA>    population    NA    NA     NA  3   e+ 0       NA
      102          102 <NA>    population    NA    NA     NA  2   e- 1       NA
      103          103 <NA>    population    NA     1     NA  9.94e+ 5       NA
      104          104 <NA>    population    NA     2     NA  8.12e+ 5       NA
      105          105 <NA>    population    NA     3     NA  6.61e+ 5       NA
      106          106 <NA>    population    NA     4     NA  5.38e+ 5       NA
      107          107 <NA>    population    NA     5     NA  4.37e+ 5       NA
      108          108 <NA>    population    NA     6     NA  3.54e+ 5       NA
      109          109 <NA>    population    NA     7     NA  2.87e+ 5       NA
      110          110 <NA>    population    NA     8     NA  2.33e+ 5       NA
      111          111 <NA>    population    NA     9     NA  1.89e+ 5       NA
      112          112 <NA>    population    NA    10     NA  1.53e+ 5       NA
      113          113 <NA>    population    NA    11     NA  1.24e+ 5       NA
      114          114 <NA>    population    NA    12     NA  5.34e+ 5       NA
      115          115 <NA>    population    NA    NA     NA  5   e- 1       NA
      116           NA <NA>    population     1    NA     NA NA              NA
      117           NA <NA>    population     2    NA     NA NA              NA
      118           NA <NA>    population     3    NA     NA NA              NA
      119           NA <NA>    population     4    NA     NA NA              NA
      120           NA <NA>    population     5    NA     NA NA              NA
      121           NA <NA>    population     6    NA     NA NA              NA
      122           NA <NA>    population     7    NA     NA NA              NA
      123           NA <NA>    population     8    NA     NA NA              NA
      124           NA <NA>    population     9    NA     NA NA              NA
      125           NA <NA>    population    10    NA     NA NA              NA
      126           NA <NA>    population    11    NA     NA NA              NA
      127           NA <NA>    population    12    NA     NA NA              NA
      128           NA <NA>    population    13    NA     NA NA              NA
      129           NA <NA>    population    14    NA     NA NA              NA
      130           NA <NA>    population    15    NA     NA NA              NA
      131           NA <NA>    population    16    NA     NA NA              NA
      132           NA <NA>    population    17    NA     NA NA              NA
      133           NA <NA>    population    18    NA     NA NA              NA
      134           NA <NA>    population    19    NA     NA NA              NA
      135           NA <NA>    population    20    NA     NA NA              NA
      136           NA <NA>    population    21    NA     NA NA              NA
      137           NA <NA>    population    22    NA     NA NA              NA
      138           NA <NA>    population    23    NA     NA NA              NA
      139           NA <NA>    population    24    NA     NA NA              NA
      140           NA <NA>    population    25    NA     NA NA              NA
      141           NA <NA>    population    26    NA     NA NA              NA
      142           NA <NA>    population    27    NA     NA NA              NA
      143           NA <NA>    population    28    NA     NA NA              NA
      144           NA <NA>    population    29    NA     NA NA              NA
      145           NA <NA>    population    30    NA     NA NA              NA
      146           NA <NA>    population    31    NA     NA NA              NA
      147           NA <NA>    population     1    NA     NA NA              NA
      148           NA <NA>    population     2    NA     NA NA              NA
      149           NA <NA>    population     3    NA     NA NA              NA
      150           NA <NA>    population     4    NA     NA NA              NA
      151           NA <NA>    population     5    NA     NA NA              NA
      152           NA <NA>    population     6    NA     NA NA              NA
      153           NA <NA>    population     7    NA     NA NA              NA
      154           NA <NA>    population     8    NA     NA NA              NA
      155           NA <NA>    population     9    NA     NA NA              NA
      156           NA <NA>    population    10    NA     NA NA              NA
      157           NA <NA>    population    11    NA     NA NA              NA
      158           NA <NA>    population    12    NA     NA NA              NA
      159           NA <NA>    population    13    NA     NA NA              NA
      160           NA <NA>    population    14    NA     NA NA              NA
      161           NA <NA>    population    15    NA     NA NA              NA
      162           NA <NA>    population    16    NA     NA NA              NA
      163           NA <NA>    population    17    NA     NA NA              NA
      164           NA <NA>    population    18    NA     NA NA              NA
      165           NA <NA>    population    19    NA     NA NA              NA
      166           NA <NA>    population    20    NA     NA NA              NA
      167           NA <NA>    population    21    NA     NA NA              NA
      168           NA <NA>    population    22    NA     NA NA              NA
      169           NA <NA>    population    23    NA     NA NA              NA
      170           NA <NA>    population    24    NA     NA NA              NA
      171           NA <NA>    population    25    NA     NA NA              NA
      172           NA <NA>    population    26    NA     NA NA              NA
      173           NA <NA>    population    27    NA     NA NA              NA
      174           NA <NA>    population    28    NA     NA NA              NA
      175           NA <NA>    population    29    NA     NA NA              NA
      176           NA <NA>    population    30    NA     NA NA              NA
      177           NA <NA>    population    31    NA     NA NA              NA
      178           NA <NA>    population     1     1     NA NA              NA
      179           NA <NA>    population     1     2     NA NA              NA
      180           NA <NA>    population     1     3     NA NA              NA
      181           NA <NA>    population     1     4     NA NA              NA
      182           NA <NA>    population     1     5     NA NA              NA
      183           NA <NA>    population     1     6     NA NA              NA
      184           NA <NA>    population     1     7     NA NA              NA
      185           NA <NA>    population     1     8     NA NA              NA
      186           NA <NA>    population     1     9     NA NA              NA
      187           NA <NA>    population     1    10     NA NA              NA
      188           NA <NA>    population     1    11     NA NA              NA
      189           NA <NA>    population     1    12     NA NA              NA
      190           NA <NA>    population     2     1     NA NA              NA
      191           NA <NA>    population     2     2     NA NA              NA
      192           NA <NA>    population     2     3     NA NA              NA
      193           NA <NA>    population     2     4     NA NA              NA
      194           NA <NA>    population     2     5     NA NA              NA
      195           NA <NA>    population     2     6     NA NA              NA
      196           NA <NA>    population     2     7     NA NA              NA
      197           NA <NA>    population     2     8     NA NA              NA
      198           NA <NA>    population     2     9     NA NA              NA
      199           NA <NA>    population     2    10     NA NA              NA
      200           NA <NA>    population     2    11     NA NA              NA
      201           NA <NA>    population     2    12     NA NA              NA
      202           NA <NA>    population     3     1     NA NA              NA
      203           NA <NA>    population     3     2     NA NA              NA
      204           NA <NA>    population     3     3     NA NA              NA
      205           NA <NA>    population     3     4     NA NA              NA
      206           NA <NA>    population     3     5     NA NA              NA
      207           NA <NA>    population     3     6     NA NA              NA
      208           NA <NA>    population     3     7     NA NA              NA
      209           NA <NA>    population     3     8     NA NA              NA
      210           NA <NA>    population     3     9     NA NA              NA
      211           NA <NA>    population     3    10     NA NA              NA
      212           NA <NA>    population     3    11     NA NA              NA
      213           NA <NA>    population     3    12     NA NA              NA
      214           NA <NA>    population     4     1     NA NA              NA
      215           NA <NA>    population     4     2     NA NA              NA
      216           NA <NA>    population     4     3     NA NA              NA
      217           NA <NA>    population     4     4     NA NA              NA
      218           NA <NA>    population     4     5     NA NA              NA
      219           NA <NA>    population     4     6     NA NA              NA
      220           NA <NA>    population     4     7     NA NA              NA
      221           NA <NA>    population     4     8     NA NA              NA
      222           NA <NA>    population     4     9     NA NA              NA
      223           NA <NA>    population     4    10     NA NA              NA
      224           NA <NA>    population     4    11     NA NA              NA
      225           NA <NA>    population     4    12     NA NA              NA
      226           NA <NA>    population     5     1     NA NA              NA
      227           NA <NA>    population     5     2     NA NA              NA
      228           NA <NA>    population     5     3     NA NA              NA
      229           NA <NA>    population     5     4     NA NA              NA
      230           NA <NA>    population     5     5     NA NA              NA
      231           NA <NA>    population     5     6     NA NA              NA
      232           NA <NA>    population     5     7     NA NA              NA
      233           NA <NA>    population     5     8     NA NA              NA
      234           NA <NA>    population     5     9     NA NA              NA
      235           NA <NA>    population     5    10     NA NA              NA
      236           NA <NA>    population     5    11     NA NA              NA
      237           NA <NA>    population     5    12     NA NA              NA
      238           NA <NA>    population     6     1     NA NA              NA
      239           NA <NA>    population     6     2     NA NA              NA
      240           NA <NA>    population     6     3     NA NA              NA
      241           NA <NA>    population     6     4     NA NA              NA
      242           NA <NA>    population     6     5     NA NA              NA
      243           NA <NA>    population     6     6     NA NA              NA
      244           NA <NA>    population     6     7     NA NA              NA
      245           NA <NA>    population     6     8     NA NA              NA
      246           NA <NA>    population     6     9     NA NA              NA
      247           NA <NA>    population     6    10     NA NA              NA
      248           NA <NA>    population     6    11     NA NA              NA
      249           NA <NA>    population     6    12     NA NA              NA
      250           NA <NA>    population     7     1     NA NA              NA
      251           NA <NA>    population     7     2     NA NA              NA
      252           NA <NA>    population     7     3     NA NA              NA
      253           NA <NA>    population     7     4     NA NA              NA
      254           NA <NA>    population     7     5     NA NA              NA
      255           NA <NA>    population     7     6     NA NA              NA
      256           NA <NA>    population     7     7     NA NA              NA
      257           NA <NA>    population     7     8     NA NA              NA
      258           NA <NA>    population     7     9     NA NA              NA
      259           NA <NA>    population     7    10     NA NA              NA
      260           NA <NA>    population     7    11     NA NA              NA
      261           NA <NA>    population     7    12     NA NA              NA
      262           NA <NA>    population     8     1     NA NA              NA
      263           NA <NA>    population     8     2     NA NA              NA
      264           NA <NA>    population     8     3     NA NA              NA
      265           NA <NA>    population     8     4     NA NA              NA
      266           NA <NA>    population     8     5     NA NA              NA
      267           NA <NA>    population     8     6     NA NA              NA
      268           NA <NA>    population     8     7     NA NA              NA
      269           NA <NA>    population     8     8     NA NA              NA
      270           NA <NA>    population     8     9     NA NA              NA
      271           NA <NA>    population     8    10     NA NA              NA
      272           NA <NA>    population     8    11     NA NA              NA
      273           NA <NA>    population     8    12     NA NA              NA
      274           NA <NA>    population     9     1     NA NA              NA
      275           NA <NA>    population     9     2     NA NA              NA
      276           NA <NA>    population     9     3     NA NA              NA
      277           NA <NA>    population     9     4     NA NA              NA
      278           NA <NA>    population     9     5     NA NA              NA
      279           NA <NA>    population     9     6     NA NA              NA
      280           NA <NA>    population     9     7     NA NA              NA
      281           NA <NA>    population     9     8     NA NA              NA
      282           NA <NA>    population     9     9     NA NA              NA
      283           NA <NA>    population     9    10     NA NA              NA
      284           NA <NA>    population     9    11     NA NA              NA
      285           NA <NA>    population     9    12     NA NA              NA
      286           NA <NA>    population    10     1     NA NA              NA
      287           NA <NA>    population    10     2     NA NA              NA
      288           NA <NA>    population    10     3     NA NA              NA
      289           NA <NA>    population    10     4     NA NA              NA
      290           NA <NA>    population    10     5     NA NA              NA
      291           NA <NA>    population    10     6     NA NA              NA
      292           NA <NA>    population    10     7     NA NA              NA
      293           NA <NA>    population    10     8     NA NA              NA
      294           NA <NA>    population    10     9     NA NA              NA
      295           NA <NA>    population    10    10     NA NA              NA
      296           NA <NA>    population    10    11     NA NA              NA
      297           NA <NA>    population    10    12     NA NA              NA
      298           NA <NA>    population    11     1     NA NA              NA
      299           NA <NA>    population    11     2     NA NA              NA
      300           NA <NA>    population    11     3     NA NA              NA
      301           NA <NA>    population    11     4     NA NA              NA
      302           NA <NA>    population    11     5     NA NA              NA
      303           NA <NA>    population    11     6     NA NA              NA
      304           NA <NA>    population    11     7     NA NA              NA
      305           NA <NA>    population    11     8     NA NA              NA
      306           NA <NA>    population    11     9     NA NA              NA
      307           NA <NA>    population    11    10     NA NA              NA
      308           NA <NA>    population    11    11     NA NA              NA
      309           NA <NA>    population    11    12     NA NA              NA
      310           NA <NA>    population    12     1     NA NA              NA
      311           NA <NA>    population    12     2     NA NA              NA
      312           NA <NA>    population    12     3     NA NA              NA
      313           NA <NA>    population    12     4     NA NA              NA
      314           NA <NA>    population    12     5     NA NA              NA
      315           NA <NA>    population    12     6     NA NA              NA
      316           NA <NA>    population    12     7     NA NA              NA
      317           NA <NA>    population    12     8     NA NA              NA
      318           NA <NA>    population    12     9     NA NA              NA
      319           NA <NA>    population    12    10     NA NA              NA
      320           NA <NA>    population    12    11     NA NA              NA
          estimation_type  distribution fitted_uncertainty input_type  lpdf log_sd
          <chr>            <chr>        <chr>              <chr>      <dbl>  <dbl>
        1 fixed_effects    <NA>         <NA>               <NA>       NA    NA
        2 fixed_effects    <NA>         <NA>               <NA>       NA    NA
        3 fixed_effects    <NA>         <NA>               <NA>       NA    NA
        4 fixed_effects    <NA>         <NA>               <NA>       NA    NA
        5 not_estimated    <NA>         <NA>               <NA>       NA    NA
        6 fixed_effects    <NA>         <NA>               <NA>       NA    NA
        7 fixed_effects    <NA>         <NA>               <NA>       NA    NA
        8 fixed_effects    <NA>         <NA>               <NA>       NA    NA
        9 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       10 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       11 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       12 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       13 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       14 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       15 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       16 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       17 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       18 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       19 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       20 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       21 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       22 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       23 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       24 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       25 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       26 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       27 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       28 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       29 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       30 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       31 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       32 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       33 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       34 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       35 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       36 not_estimated    <NA>         <NA>               <NA>       NA    NA
       37 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       38 not_estimated    <NA>         <NA>               <NA>       NA    NA
       39 not_estimated    <NA>         <NA>               <NA>       NA    NA
       40 not_estimated    <NA>         <NA>               <NA>       NA    NA
       41 not_estimated    <NA>         <NA>               <NA>       NA    NA
       42 not_estimated    <NA>         <NA>               <NA>       NA    NA
       43 not_estimated    <NA>         <NA>               <NA>       NA    NA
       44 not_estimated    <NA>         <NA>               <NA>       NA    NA
       45 not_estimated    <NA>         <NA>               <NA>       NA    NA
       46 not_estimated    <NA>         <NA>               <NA>       NA    NA
       47 not_estimated    <NA>         <NA>               <NA>       NA    NA
       48 not_estimated    <NA>         <NA>               <NA>       NA    NA
       49 not_estimated    <NA>         <NA>               <NA>       NA    NA
       50 not_estimated    <NA>         <NA>               <NA>       NA    NA
       51 not_estimated    <NA>         <NA>               <NA>       NA    NA
       52 not_estimated    <NA>         <NA>               <NA>       NA    NA
       53 not_estimated    <NA>         <NA>               <NA>       NA    NA
       54 not_estimated    <NA>         <NA>               <NA>       NA    NA
       55 not_estimated    <NA>         <NA>               <NA>       NA    NA
       56 not_estimated    <NA>         <NA>               <NA>       NA    NA
       57 not_estimated    <NA>         <NA>               <NA>       NA    NA
       58 not_estimated    <NA>         <NA>               <NA>       NA    NA
       59 not_estimated    <NA>         <NA>               <NA>       NA    NA
       60 not_estimated    <NA>         <NA>               <NA>       NA    NA
       61 not_estimated    <NA>         <NA>               <NA>       NA    NA
       62 not_estimated    <NA>         <NA>               <NA>       NA    NA
       63 not_estimated    <NA>         <NA>               <NA>       NA    NA
       64 not_estimated    <NA>         <NA>               <NA>       NA    NA
       65 not_estimated    <NA>         <NA>               <NA>       NA    NA
       66 not_estimated    <NA>         <NA>               <NA>       NA    NA
       67 not_estimated    <NA>         <NA>               <NA>       NA    NA
       68 fixed_effects    <NA>         <NA>               <NA>       NA    NA
       69 not_estimated    <NA>         <NA>               <NA>       NA    NA
       70 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       71 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       72 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       73 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       74 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       75 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       76 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       77 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       78 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       79 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       80 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       81 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       82 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       83 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       84 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       85 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       86 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       87 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       88 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       89 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       90 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       91 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       92 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       93 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       94 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       95 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       96 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       97 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       98 random_effects   <NA>         <NA>               <NA>       -9.91 -0.916
       99 fixed_effects    normal       <NA>               <NA>       NA    NA
      100 not_estimated    <NA>         <NA>               <NA>       NA    NA
      101 not_estimated    <NA>         <NA>               <NA>       NA    NA
      102 not_estimated    <NA>         <NA>               <NA>       NA    NA
      103 fixed_effects    <NA>         <NA>               <NA>       NA    NA
      104 fixed_effects    <NA>         <NA>               <NA>       NA    NA
      105 fixed_effects    <NA>         <NA>               <NA>       NA    NA
      106 fixed_effects    <NA>         <NA>               <NA>       NA    NA
      107 fixed_effects    <NA>         <NA>               <NA>       NA    NA
      108 fixed_effects    <NA>         <NA>               <NA>       NA    NA
      109 fixed_effects    <NA>         <NA>               <NA>       NA    NA
      110 fixed_effects    <NA>         <NA>               <NA>       NA    NA
      111 fixed_effects    <NA>         <NA>               <NA>       NA    NA
      112 fixed_effects    <NA>         <NA>               <NA>       NA    NA
      113 fixed_effects    <NA>         <NA>               <NA>       NA    NA
      114 fixed_effects    <NA>         <NA>               <NA>       NA    NA
      115 not_estimated    <NA>         <NA>               <NA>       NA    NA
      116 derived_quantity <NA>         <NA>               <NA>       NA    NA
      117 derived_quantity <NA>         <NA>               <NA>       NA    NA
      118 derived_quantity <NA>         <NA>               <NA>       NA    NA
      119 derived_quantity <NA>         <NA>               <NA>       NA    NA
      120 derived_quantity <NA>         <NA>               <NA>       NA    NA
      121 derived_quantity <NA>         <NA>               <NA>       NA    NA
      122 derived_quantity <NA>         <NA>               <NA>       NA    NA
      123 derived_quantity <NA>         <NA>               <NA>       NA    NA
      124 derived_quantity <NA>         <NA>               <NA>       NA    NA
      125 derived_quantity <NA>         <NA>               <NA>       NA    NA
      126 derived_quantity <NA>         <NA>               <NA>       NA    NA
      127 derived_quantity <NA>         <NA>               <NA>       NA    NA
      128 derived_quantity <NA>         <NA>               <NA>       NA    NA
      129 derived_quantity <NA>         <NA>               <NA>       NA    NA
      130 derived_quantity <NA>         <NA>               <NA>       NA    NA
      131 derived_quantity <NA>         <NA>               <NA>       NA    NA
      132 derived_quantity <NA>         <NA>               <NA>       NA    NA
      133 derived_quantity <NA>         <NA>               <NA>       NA    NA
      134 derived_quantity <NA>         <NA>               <NA>       NA    NA
      135 derived_quantity <NA>         <NA>               <NA>       NA    NA
      136 derived_quantity <NA>         <NA>               <NA>       NA    NA
      137 derived_quantity <NA>         <NA>               <NA>       NA    NA
      138 derived_quantity <NA>         <NA>               <NA>       NA    NA
      139 derived_quantity <NA>         <NA>               <NA>       NA    NA
      140 derived_quantity <NA>         <NA>               <NA>       NA    NA
      141 derived_quantity <NA>         <NA>               <NA>       NA    NA
      142 derived_quantity <NA>         <NA>               <NA>       NA    NA
      143 derived_quantity <NA>         <NA>               <NA>       NA    NA
      144 derived_quantity <NA>         <NA>               <NA>       NA    NA
      145 derived_quantity <NA>         <NA>               <NA>       NA    NA
      146 derived_quantity <NA>         <NA>               <NA>       NA    NA
      147 derived_quantity <NA>         <NA>               <NA>       NA    NA
      148 derived_quantity <NA>         <NA>               <NA>       NA    NA
      149 derived_quantity <NA>         <NA>               <NA>       NA    NA
      150 derived_quantity <NA>         <NA>               <NA>       NA    NA
      151 derived_quantity <NA>         <NA>               <NA>       NA    NA
      152 derived_quantity <NA>         <NA>               <NA>       NA    NA
      153 derived_quantity <NA>         <NA>               <NA>       NA    NA
      154 derived_quantity <NA>         <NA>               <NA>       NA    NA
      155 derived_quantity <NA>         <NA>               <NA>       NA    NA
      156 derived_quantity <NA>         <NA>               <NA>       NA    NA
      157 derived_quantity <NA>         <NA>               <NA>       NA    NA
      158 derived_quantity <NA>         <NA>               <NA>       NA    NA
      159 derived_quantity <NA>         <NA>               <NA>       NA    NA
      160 derived_quantity <NA>         <NA>               <NA>       NA    NA
      161 derived_quantity <NA>         <NA>               <NA>       NA    NA
      162 derived_quantity <NA>         <NA>               <NA>       NA    NA
      163 derived_quantity <NA>         <NA>               <NA>       NA    NA
      164 derived_quantity <NA>         <NA>               <NA>       NA    NA
      165 derived_quantity <NA>         <NA>               <NA>       NA    NA
      166 derived_quantity <NA>         <NA>               <NA>       NA    NA
      167 derived_quantity <NA>         <NA>               <NA>       NA    NA
      168 derived_quantity <NA>         <NA>               <NA>       NA    NA
      169 derived_quantity <NA>         <NA>               <NA>       NA    NA
      170 derived_quantity <NA>         <NA>               <NA>       NA    NA
      171 derived_quantity <NA>         <NA>               <NA>       NA    NA
      172 derived_quantity <NA>         <NA>               <NA>       NA    NA
      173 derived_quantity <NA>         <NA>               <NA>       NA    NA
      174 derived_quantity <NA>         <NA>               <NA>       NA    NA
      175 derived_quantity <NA>         <NA>               <NA>       NA    NA
      176 derived_quantity <NA>         <NA>               <NA>       NA    NA
      177 derived_quantity <NA>         <NA>               <NA>       NA    NA
      178 derived_quantity <NA>         <NA>               <NA>       NA    NA
      179 derived_quantity <NA>         <NA>               <NA>       NA    NA
      180 derived_quantity <NA>         <NA>               <NA>       NA    NA
      181 derived_quantity <NA>         <NA>               <NA>       NA    NA
      182 derived_quantity <NA>         <NA>               <NA>       NA    NA
      183 derived_quantity <NA>         <NA>               <NA>       NA    NA
      184 derived_quantity <NA>         <NA>               <NA>       NA    NA
      185 derived_quantity <NA>         <NA>               <NA>       NA    NA
      186 derived_quantity <NA>         <NA>               <NA>       NA    NA
      187 derived_quantity <NA>         <NA>               <NA>       NA    NA
      188 derived_quantity <NA>         <NA>               <NA>       NA    NA
      189 derived_quantity <NA>         <NA>               <NA>       NA    NA
      190 derived_quantity <NA>         <NA>               <NA>       NA    NA
      191 derived_quantity <NA>         <NA>               <NA>       NA    NA
      192 derived_quantity <NA>         <NA>               <NA>       NA    NA
      193 derived_quantity <NA>         <NA>               <NA>       NA    NA
      194 derived_quantity <NA>         <NA>               <NA>       NA    NA
      195 derived_quantity <NA>         <NA>               <NA>       NA    NA
      196 derived_quantity <NA>         <NA>               <NA>       NA    NA
      197 derived_quantity <NA>         <NA>               <NA>       NA    NA
      198 derived_quantity <NA>         <NA>               <NA>       NA    NA
      199 derived_quantity <NA>         <NA>               <NA>       NA    NA
      200 derived_quantity <NA>         <NA>               <NA>       NA    NA
      201 derived_quantity <NA>         <NA>               <NA>       NA    NA
      202 derived_quantity <NA>         <NA>               <NA>       NA    NA
      203 derived_quantity <NA>         <NA>               <NA>       NA    NA
      204 derived_quantity <NA>         <NA>               <NA>       NA    NA
      205 derived_quantity <NA>         <NA>               <NA>       NA    NA
      206 derived_quantity <NA>         <NA>               <NA>       NA    NA
      207 derived_quantity <NA>         <NA>               <NA>       NA    NA
      208 derived_quantity <NA>         <NA>               <NA>       NA    NA
      209 derived_quantity <NA>         <NA>               <NA>       NA    NA
      210 derived_quantity <NA>         <NA>               <NA>       NA    NA
      211 derived_quantity <NA>         <NA>               <NA>       NA    NA
      212 derived_quantity <NA>         <NA>               <NA>       NA    NA
      213 derived_quantity <NA>         <NA>               <NA>       NA    NA
      214 derived_quantity <NA>         <NA>               <NA>       NA    NA
      215 derived_quantity <NA>         <NA>               <NA>       NA    NA
      216 derived_quantity <NA>         <NA>               <NA>       NA    NA
      217 derived_quantity <NA>         <NA>               <NA>       NA    NA
      218 derived_quantity <NA>         <NA>               <NA>       NA    NA
      219 derived_quantity <NA>         <NA>               <NA>       NA    NA
      220 derived_quantity <NA>         <NA>               <NA>       NA    NA
      221 derived_quantity <NA>         <NA>               <NA>       NA    NA
      222 derived_quantity <NA>         <NA>               <NA>       NA    NA
      223 derived_quantity <NA>         <NA>               <NA>       NA    NA
      224 derived_quantity <NA>         <NA>               <NA>       NA    NA
      225 derived_quantity <NA>         <NA>               <NA>       NA    NA
      226 derived_quantity <NA>         <NA>               <NA>       NA    NA
      227 derived_quantity <NA>         <NA>               <NA>       NA    NA
      228 derived_quantity <NA>         <NA>               <NA>       NA    NA
      229 derived_quantity <NA>         <NA>               <NA>       NA    NA
      230 derived_quantity <NA>         <NA>               <NA>       NA    NA
      231 derived_quantity <NA>         <NA>               <NA>       NA    NA
      232 derived_quantity <NA>         <NA>               <NA>       NA    NA
      233 derived_quantity <NA>         <NA>               <NA>       NA    NA
      234 derived_quantity <NA>         <NA>               <NA>       NA    NA
      235 derived_quantity <NA>         <NA>               <NA>       NA    NA
      236 derived_quantity <NA>         <NA>               <NA>       NA    NA
      237 derived_quantity <NA>         <NA>               <NA>       NA    NA
      238 derived_quantity <NA>         <NA>               <NA>       NA    NA
      239 derived_quantity <NA>         <NA>               <NA>       NA    NA
      240 derived_quantity <NA>         <NA>               <NA>       NA    NA
      241 derived_quantity <NA>         <NA>               <NA>       NA    NA
      242 derived_quantity <NA>         <NA>               <NA>       NA    NA
      243 derived_quantity <NA>         <NA>               <NA>       NA    NA
      244 derived_quantity <NA>         <NA>               <NA>       NA    NA
      245 derived_quantity <NA>         <NA>               <NA>       NA    NA
      246 derived_quantity <NA>         <NA>               <NA>       NA    NA
      247 derived_quantity <NA>         <NA>               <NA>       NA    NA
      248 derived_quantity <NA>         <NA>               <NA>       NA    NA
      249 derived_quantity <NA>         <NA>               <NA>       NA    NA
      250 derived_quantity <NA>         <NA>               <NA>       NA    NA
      251 derived_quantity <NA>         <NA>               <NA>       NA    NA
      252 derived_quantity <NA>         <NA>               <NA>       NA    NA
      253 derived_quantity <NA>         <NA>               <NA>       NA    NA
      254 derived_quantity <NA>         <NA>               <NA>       NA    NA
      255 derived_quantity <NA>         <NA>               <NA>       NA    NA
      256 derived_quantity <NA>         <NA>               <NA>       NA    NA
      257 derived_quantity <NA>         <NA>               <NA>       NA    NA
      258 derived_quantity <NA>         <NA>               <NA>       NA    NA
      259 derived_quantity <NA>         <NA>               <NA>       NA    NA
      260 derived_quantity <NA>         <NA>               <NA>       NA    NA
      261 derived_quantity <NA>         <NA>               <NA>       NA    NA
      262 derived_quantity <NA>         <NA>               <NA>       NA    NA
      263 derived_quantity <NA>         <NA>               <NA>       NA    NA
      264 derived_quantity <NA>         <NA>               <NA>       NA    NA
      265 derived_quantity <NA>         <NA>               <NA>       NA    NA
      266 derived_quantity <NA>         <NA>               <NA>       NA    NA
      267 derived_quantity <NA>         <NA>               <NA>       NA    NA
      268 derived_quantity <NA>         <NA>               <NA>       NA    NA
      269 derived_quantity <NA>         <NA>               <NA>       NA    NA
      270 derived_quantity <NA>         <NA>               <NA>       NA    NA
      271 derived_quantity <NA>         <NA>               <NA>       NA    NA
      272 derived_quantity <NA>         <NA>               <NA>       NA    NA
      273 derived_quantity <NA>         <NA>               <NA>       NA    NA
      274 derived_quantity <NA>         <NA>               <NA>       NA    NA
      275 derived_quantity <NA>         <NA>               <NA>       NA    NA
      276 derived_quantity <NA>         <NA>               <NA>       NA    NA
      277 derived_quantity <NA>         <NA>               <NA>       NA    NA
      278 derived_quantity <NA>         <NA>               <NA>       NA    NA
      279 derived_quantity <NA>         <NA>               <NA>       NA    NA
      280 derived_quantity <NA>         <NA>               <NA>       NA    NA
      281 derived_quantity <NA>         <NA>               <NA>       NA    NA
      282 derived_quantity <NA>         <NA>               <NA>       NA    NA
      283 derived_quantity <NA>         <NA>               <NA>       NA    NA
      284 derived_quantity <NA>         <NA>               <NA>       NA    NA
      285 derived_quantity <NA>         <NA>               <NA>       NA    NA
      286 derived_quantity <NA>         <NA>               <NA>       NA    NA
      287 derived_quantity <NA>         <NA>               <NA>       NA    NA
      288 derived_quantity <NA>         <NA>               <NA>       NA    NA
      289 derived_quantity <NA>         <NA>               <NA>       NA    NA
      290 derived_quantity <NA>         <NA>               <NA>       NA    NA
      291 derived_quantity <NA>         <NA>               <NA>       NA    NA
      292 derived_quantity <NA>         <NA>               <NA>       NA    NA
      293 derived_quantity <NA>         <NA>               <NA>       NA    NA
      294 derived_quantity <NA>         <NA>               <NA>       NA    NA
      295 derived_quantity <NA>         <NA>               <NA>       NA    NA
      296 derived_quantity <NA>         <NA>               <NA>       NA    NA
      297 derived_quantity <NA>         <NA>               <NA>       NA    NA
      298 derived_quantity <NA>         <NA>               <NA>       NA    NA
      299 derived_quantity <NA>         <NA>               <NA>       NA    NA
      300 derived_quantity <NA>         <NA>               <NA>       NA    NA
      301 derived_quantity <NA>         <NA>               <NA>       NA    NA
      302 derived_quantity <NA>         <NA>               <NA>       NA    NA
      303 derived_quantity <NA>         <NA>               <NA>       NA    NA
      304 derived_quantity <NA>         <NA>               <NA>       NA    NA
      305 derived_quantity <NA>         <NA>               <NA>       NA    NA
      306 derived_quantity <NA>         <NA>               <NA>       NA    NA
      307 derived_quantity <NA>         <NA>               <NA>       NA    NA
      308 derived_quantity <NA>         <NA>               <NA>       NA    NA
      309 derived_quantity <NA>         <NA>               <NA>       NA    NA
      310 derived_quantity <NA>         <NA>               <NA>       NA    NA
      311 derived_quantity <NA>         <NA>               <NA>       NA    NA
      312 derived_quantity <NA>         <NA>               <NA>       NA    NA
      313 derived_quantity <NA>         <NA>               <NA>       NA    NA
      314 derived_quantity <NA>         <NA>               <NA>       NA    NA
      315 derived_quantity <NA>         <NA>               <NA>       NA    NA
      316 derived_quantity <NA>         <NA>               <NA>       NA    NA
      317 derived_quantity <NA>         <NA>               <NA>       NA    NA
      318 derived_quantity <NA>         <NA>               <NA>       NA    NA
      319 derived_quantity <NA>         <NA>               <NA>       NA    NA
      320 derived_quantity <NA>         <NA>               <NA>       NA    NA
      # i 13,289 more rows

# `get_estimates()` works with estimation run

    Code
      estimates_snapshot <- dplyr::select(estimates_big_optimized, -estimated,
        -expected, -uncertainty, -gradient, -likelihood, -log_like_cv)
      estimates_snapshot_lines <- capture.output(print(estimates_snapshot, n = 320,
        width = Inf))
      cat(trimws(estimates_snapshot_lines, which = "right"), sep = "\n")
    Output
      # A tibble: 13,609 x 20
          module           module_id form         label                type   type_id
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
       36 Fleet                    1 <NA>         Fmort_multiplier     vector      NA
       37 Catchability             2 Linear       q                    vector      NA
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
       67 Fleet                    2 <NA>         Fmort                vector      NA
       68 Recruitment              1 BevertonHolt R0                   vector      NA
       69 Recruitment              1 BevertonHolt steepness            vector      NA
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
       98 Recruitment              1 BevertonHolt log_devs             vector      NA
       99 Recruitment              1 BevertonHolt sd                   vector      NA
      100 Maturity                 1 Logistic     inflection_point     vector      NA
      101 Maturity                 1 Logistic     slope                vector      NA
      102 NaturalMortality         1 AgeSpecific  M                    vector      NA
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
      114 InitialNumbers           1 Free         init_naa             vector      NA
      115 Population              NA <NA>         proportion_female    vector      NA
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
      146 Population              NA <NA>         biomass              <NA>        NA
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
      177 Population              NA <NA>         expected_recruitment <NA>        NA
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
          parameter_id fleet   population  year   age length     input observed
                 <int> <chr>   <chr>      <int> <dbl>  <dbl>     <dbl>    <dbl>
        1            1 fleet1  population    NA    NA     NA  2   e+ 0       NA
        2            2 fleet1  population    NA    NA     NA  1   e+ 0       NA
        3            3 survey1 population    NA    NA     NA  1.5 e+ 0       NA
        4            4 survey1 population    NA    NA     NA  2   e+ 0       NA
        5            5 fleet1  population    NA    NA     NA  1   e+ 0       NA
        6            6 fleet1  population     1    NA     NA  9.46e- 3       NA
        7            7 fleet1  population     2    NA     NA  2.73e- 2       NA
        8            8 fleet1  population     3    NA     NA  4.51e- 2       NA
        9            9 fleet1  population     4    NA     NA  6.10e- 2       NA
       10           10 fleet1  population     5    NA     NA  4.86e- 2       NA
       11           11 fleet1  population     6    NA     NA  8.74e- 2       NA
       12           12 fleet1  population     7    NA     NA  8.84e- 2       NA
       13           13 fleet1  population     8    NA     NA  1.87e- 1       NA
       14           14 fleet1  population     9    NA     NA  1.09e- 1       NA
       15           15 fleet1  population    10    NA     NA  1.33e- 1       NA
       16           16 fleet1  population    11    NA     NA  1.51e- 1       NA
       17           17 fleet1  population    12    NA     NA  1.61e- 1       NA
       18           18 fleet1  population    13    NA     NA  1.17e- 1       NA
       19           19 fleet1  population    14    NA     NA  1.69e- 1       NA
       20           20 fleet1  population    15    NA     NA  1.80e- 1       NA
       21           21 fleet1  population    16    NA     NA  1.61e- 1       NA
       22           22 fleet1  population    17    NA     NA  3.15e- 1       NA
       23           23 fleet1  population    18    NA     NA  2.57e- 1       NA
       24           24 fleet1  population    19    NA     NA  2.55e- 1       NA
       25           25 fleet1  population    20    NA     NA  2.51e- 1       NA
       26           26 fleet1  population    21    NA     NA  3.49e- 1       NA
       27           27 fleet1  population    22    NA     NA  2.54e- 1       NA
       28           28 fleet1  population    23    NA     NA  4.18e- 1       NA
       29           29 fleet1  population    24    NA     NA  3.46e- 1       NA
       30           30 fleet1  population    25    NA     NA  3.44e- 1       NA
       31           31 fleet1  population    26    NA     NA  3.14e- 1       NA
       32           32 fleet1  population    27    NA     NA  3.08e- 1       NA
       33           33 fleet1  population    28    NA     NA  4.32e- 1       NA
       34           34 fleet1  population    29    NA     NA  3.28e- 1       NA
       35           35 fleet1  population    30    NA     NA  5.00e- 1       NA
       36           36 fleet1  population    NA    NA     NA  1   e+ 0       NA
       37           37 survey1 population    NA    NA     NA  3.32e- 7       NA
       38           38 survey1 population     1    NA     NA  1.38e-87       NA
       39           39 survey1 population     2    NA     NA  1.38e-87       NA
       40           40 survey1 population     3    NA     NA  1.38e-87       NA
       41           41 survey1 population     4    NA     NA  1.38e-87       NA
       42           42 survey1 population     5    NA     NA  1.38e-87       NA
       43           43 survey1 population     6    NA     NA  1.38e-87       NA
       44           44 survey1 population     7    NA     NA  1.38e-87       NA
       45           45 survey1 population     8    NA     NA  1.38e-87       NA
       46           46 survey1 population     9    NA     NA  1.38e-87       NA
       47           47 survey1 population    10    NA     NA  1.38e-87       NA
       48           48 survey1 population    11    NA     NA  1.38e-87       NA
       49           49 survey1 population    12    NA     NA  1.38e-87       NA
       50           50 survey1 population    13    NA     NA  1.38e-87       NA
       51           51 survey1 population    14    NA     NA  1.38e-87       NA
       52           52 survey1 population    15    NA     NA  1.38e-87       NA
       53           53 survey1 population    16    NA     NA  1.38e-87       NA
       54           54 survey1 population    17    NA     NA  1.38e-87       NA
       55           55 survey1 population    18    NA     NA  1.38e-87       NA
       56           56 survey1 population    19    NA     NA  1.38e-87       NA
       57           57 survey1 population    20    NA     NA  1.38e-87       NA
       58           58 survey1 population    21    NA     NA  1.38e-87       NA
       59           59 survey1 population    22    NA     NA  1.38e-87       NA
       60           60 survey1 population    23    NA     NA  1.38e-87       NA
       61           61 survey1 population    24    NA     NA  1.38e-87       NA
       62           62 survey1 population    25    NA     NA  1.38e-87       NA
       63           63 survey1 population    26    NA     NA  1.38e-87       NA
       64           64 survey1 population    27    NA     NA  1.38e-87       NA
       65           65 survey1 population    28    NA     NA  1.38e-87       NA
       66           66 survey1 population    29    NA     NA  1.38e-87       NA
       67           67 survey1 population    30    NA     NA  1.38e-87       NA
       68           68 <NA>    population    NA    NA     NA  1   e+ 6       NA
       69           69 <NA>    population    NA    NA     NA  7.5 e- 1       NA
       70           70 <NA>    population     2    NA     NA  4.38e- 1       NA
       71           71 <NA>    population     3    NA     NA -1.33e- 1       NA
       72           72 <NA>    population     4    NA     NA -4.33e- 1       NA
       73           73 <NA>    population     5    NA     NA  6.49e- 1       NA
       74           74 <NA>    population     6    NA     NA  5.06e- 1       NA
       75           75 <NA>    population     7    NA     NA -6.96e- 2       NA
       76           76 <NA>    population     8    NA     NA  3.02e- 1       NA
       77           77 <NA>    population     9    NA     NA -8.26e- 2       NA
       78           78 <NA>    population    10    NA     NA  2.07e- 1       NA
       79           79 <NA>    population    11    NA     NA  1.53e- 1       NA
       80           80 <NA>    population    12    NA     NA -2.17e- 1       NA
       81           81 <NA>    population    13    NA     NA -1.33e- 1       NA
       82           82 <NA>    population    14    NA     NA  1.12e- 1       NA
       83           83 <NA>    population    15    NA     NA -1.07e- 1       NA
       84           84 <NA>    population    16    NA     NA  2.69e- 1       NA
       85           85 <NA>    population    17    NA     NA  2.41e- 1       NA
       86           86 <NA>    population    18    NA     NA -5.45e- 1       NA
       87           87 <NA>    population    19    NA     NA -2.37e- 1       NA
       88           88 <NA>    population    20    NA     NA -5.85e- 1       NA
       89           89 <NA>    population    21    NA     NA  3.01e- 1       NA
       90           90 <NA>    population    22    NA     NA  2.19e- 1       NA
       91           91 <NA>    population    23    NA     NA -2.23e- 1       NA
       92           92 <NA>    population    24    NA     NA -5.14e- 1       NA
       93           93 <NA>    population    25    NA     NA  1.57e- 1       NA
       94           94 <NA>    population    26    NA     NA -5.40e- 1       NA
       95           95 <NA>    population    27    NA     NA -1.96e- 1       NA
       96           96 <NA>    population    28    NA     NA  2.01e- 1       NA
       97           97 <NA>    population    29    NA     NA  3.72e- 1       NA
       98           98 <NA>    population    30    NA     NA -7.16e- 2       NA
       99           99 <NA>    population    NA    NA     NA  4   e- 1       NA
      100          100 <NA>    population    NA    NA     NA  2.25e+ 0       NA
      101          101 <NA>    population    NA    NA     NA  3   e+ 0       NA
      102          102 <NA>    population    NA    NA     NA  2   e- 1       NA
      103          103 <NA>    population    NA     1     NA  9.94e+ 5       NA
      104          104 <NA>    population    NA     2     NA  8.12e+ 5       NA
      105          105 <NA>    population    NA     3     NA  6.61e+ 5       NA
      106          106 <NA>    population    NA     4     NA  5.38e+ 5       NA
      107          107 <NA>    population    NA     5     NA  4.37e+ 5       NA
      108          108 <NA>    population    NA     6     NA  3.54e+ 5       NA
      109          109 <NA>    population    NA     7     NA  2.87e+ 5       NA
      110          110 <NA>    population    NA     8     NA  2.33e+ 5       NA
      111          111 <NA>    population    NA     9     NA  1.89e+ 5       NA
      112          112 <NA>    population    NA    10     NA  1.53e+ 5       NA
      113          113 <NA>    population    NA    11     NA  1.24e+ 5       NA
      114          114 <NA>    population    NA    12     NA  5.34e+ 5       NA
      115          115 <NA>    population    NA    NA     NA  5   e- 1       NA
      116           NA <NA>    population     1    NA     NA NA              NA
      117           NA <NA>    population     2    NA     NA NA              NA
      118           NA <NA>    population     3    NA     NA NA              NA
      119           NA <NA>    population     4    NA     NA NA              NA
      120           NA <NA>    population     5    NA     NA NA              NA
      121           NA <NA>    population     6    NA     NA NA              NA
      122           NA <NA>    population     7    NA     NA NA              NA
      123           NA <NA>    population     8    NA     NA NA              NA
      124           NA <NA>    population     9    NA     NA NA              NA
      125           NA <NA>    population    10    NA     NA NA              NA
      126           NA <NA>    population    11    NA     NA NA              NA
      127           NA <NA>    population    12    NA     NA NA              NA
      128           NA <NA>    population    13    NA     NA NA              NA
      129           NA <NA>    population    14    NA     NA NA              NA
      130           NA <NA>    population    15    NA     NA NA              NA
      131           NA <NA>    population    16    NA     NA NA              NA
      132           NA <NA>    population    17    NA     NA NA              NA
      133           NA <NA>    population    18    NA     NA NA              NA
      134           NA <NA>    population    19    NA     NA NA              NA
      135           NA <NA>    population    20    NA     NA NA              NA
      136           NA <NA>    population    21    NA     NA NA              NA
      137           NA <NA>    population    22    NA     NA NA              NA
      138           NA <NA>    population    23    NA     NA NA              NA
      139           NA <NA>    population    24    NA     NA NA              NA
      140           NA <NA>    population    25    NA     NA NA              NA
      141           NA <NA>    population    26    NA     NA NA              NA
      142           NA <NA>    population    27    NA     NA NA              NA
      143           NA <NA>    population    28    NA     NA NA              NA
      144           NA <NA>    population    29    NA     NA NA              NA
      145           NA <NA>    population    30    NA     NA NA              NA
      146           NA <NA>    population    31    NA     NA NA              NA
      147           NA <NA>    population     1    NA     NA NA              NA
      148           NA <NA>    population     2    NA     NA NA              NA
      149           NA <NA>    population     3    NA     NA NA              NA
      150           NA <NA>    population     4    NA     NA NA              NA
      151           NA <NA>    population     5    NA     NA NA              NA
      152           NA <NA>    population     6    NA     NA NA              NA
      153           NA <NA>    population     7    NA     NA NA              NA
      154           NA <NA>    population     8    NA     NA NA              NA
      155           NA <NA>    population     9    NA     NA NA              NA
      156           NA <NA>    population    10    NA     NA NA              NA
      157           NA <NA>    population    11    NA     NA NA              NA
      158           NA <NA>    population    12    NA     NA NA              NA
      159           NA <NA>    population    13    NA     NA NA              NA
      160           NA <NA>    population    14    NA     NA NA              NA
      161           NA <NA>    population    15    NA     NA NA              NA
      162           NA <NA>    population    16    NA     NA NA              NA
      163           NA <NA>    population    17    NA     NA NA              NA
      164           NA <NA>    population    18    NA     NA NA              NA
      165           NA <NA>    population    19    NA     NA NA              NA
      166           NA <NA>    population    20    NA     NA NA              NA
      167           NA <NA>    population    21    NA     NA NA              NA
      168           NA <NA>    population    22    NA     NA NA              NA
      169           NA <NA>    population    23    NA     NA NA              NA
      170           NA <NA>    population    24    NA     NA NA              NA
      171           NA <NA>    population    25    NA     NA NA              NA
      172           NA <NA>    population    26    NA     NA NA              NA
      173           NA <NA>    population    27    NA     NA NA              NA
      174           NA <NA>    population    28    NA     NA NA              NA
      175           NA <NA>    population    29    NA     NA NA              NA
      176           NA <NA>    population    30    NA     NA NA              NA
      177           NA <NA>    population    31    NA     NA NA              NA
      178           NA <NA>    population     1     1     NA NA              NA
      179           NA <NA>    population     1     2     NA NA              NA
      180           NA <NA>    population     1     3     NA NA              NA
      181           NA <NA>    population     1     4     NA NA              NA
      182           NA <NA>    population     1     5     NA NA              NA
      183           NA <NA>    population     1     6     NA NA              NA
      184           NA <NA>    population     1     7     NA NA              NA
      185           NA <NA>    population     1     8     NA NA              NA
      186           NA <NA>    population     1     9     NA NA              NA
      187           NA <NA>    population     1    10     NA NA              NA
      188           NA <NA>    population     1    11     NA NA              NA
      189           NA <NA>    population     1    12     NA NA              NA
      190           NA <NA>    population     2     1     NA NA              NA
      191           NA <NA>    population     2     2     NA NA              NA
      192           NA <NA>    population     2     3     NA NA              NA
      193           NA <NA>    population     2     4     NA NA              NA
      194           NA <NA>    population     2     5     NA NA              NA
      195           NA <NA>    population     2     6     NA NA              NA
      196           NA <NA>    population     2     7     NA NA              NA
      197           NA <NA>    population     2     8     NA NA              NA
      198           NA <NA>    population     2     9     NA NA              NA
      199           NA <NA>    population     2    10     NA NA              NA
      200           NA <NA>    population     2    11     NA NA              NA
      201           NA <NA>    population     2    12     NA NA              NA
      202           NA <NA>    population     3     1     NA NA              NA
      203           NA <NA>    population     3     2     NA NA              NA
      204           NA <NA>    population     3     3     NA NA              NA
      205           NA <NA>    population     3     4     NA NA              NA
      206           NA <NA>    population     3     5     NA NA              NA
      207           NA <NA>    population     3     6     NA NA              NA
      208           NA <NA>    population     3     7     NA NA              NA
      209           NA <NA>    population     3     8     NA NA              NA
      210           NA <NA>    population     3     9     NA NA              NA
      211           NA <NA>    population     3    10     NA NA              NA
      212           NA <NA>    population     3    11     NA NA              NA
      213           NA <NA>    population     3    12     NA NA              NA
      214           NA <NA>    population     4     1     NA NA              NA
      215           NA <NA>    population     4     2     NA NA              NA
      216           NA <NA>    population     4     3     NA NA              NA
      217           NA <NA>    population     4     4     NA NA              NA
      218           NA <NA>    population     4     5     NA NA              NA
      219           NA <NA>    population     4     6     NA NA              NA
      220           NA <NA>    population     4     7     NA NA              NA
      221           NA <NA>    population     4     8     NA NA              NA
      222           NA <NA>    population     4     9     NA NA              NA
      223           NA <NA>    population     4    10     NA NA              NA
      224           NA <NA>    population     4    11     NA NA              NA
      225           NA <NA>    population     4    12     NA NA              NA
      226           NA <NA>    population     5     1     NA NA              NA
      227           NA <NA>    population     5     2     NA NA              NA
      228           NA <NA>    population     5     3     NA NA              NA
      229           NA <NA>    population     5     4     NA NA              NA
      230           NA <NA>    population     5     5     NA NA              NA
      231           NA <NA>    population     5     6     NA NA              NA
      232           NA <NA>    population     5     7     NA NA              NA
      233           NA <NA>    population     5     8     NA NA              NA
      234           NA <NA>    population     5     9     NA NA              NA
      235           NA <NA>    population     5    10     NA NA              NA
      236           NA <NA>    population     5    11     NA NA              NA
      237           NA <NA>    population     5    12     NA NA              NA
      238           NA <NA>    population     6     1     NA NA              NA
      239           NA <NA>    population     6     2     NA NA              NA
      240           NA <NA>    population     6     3     NA NA              NA
      241           NA <NA>    population     6     4     NA NA              NA
      242           NA <NA>    population     6     5     NA NA              NA
      243           NA <NA>    population     6     6     NA NA              NA
      244           NA <NA>    population     6     7     NA NA              NA
      245           NA <NA>    population     6     8     NA NA              NA
      246           NA <NA>    population     6     9     NA NA              NA
      247           NA <NA>    population     6    10     NA NA              NA
      248           NA <NA>    population     6    11     NA NA              NA
      249           NA <NA>    population     6    12     NA NA              NA
      250           NA <NA>    population     7     1     NA NA              NA
      251           NA <NA>    population     7     2     NA NA              NA
      252           NA <NA>    population     7     3     NA NA              NA
      253           NA <NA>    population     7     4     NA NA              NA
      254           NA <NA>    population     7     5     NA NA              NA
      255           NA <NA>    population     7     6     NA NA              NA
      256           NA <NA>    population     7     7     NA NA              NA
      257           NA <NA>    population     7     8     NA NA              NA
      258           NA <NA>    population     7     9     NA NA              NA
      259           NA <NA>    population     7    10     NA NA              NA
      260           NA <NA>    population     7    11     NA NA              NA
      261           NA <NA>    population     7    12     NA NA              NA
      262           NA <NA>    population     8     1     NA NA              NA
      263           NA <NA>    population     8     2     NA NA              NA
      264           NA <NA>    population     8     3     NA NA              NA
      265           NA <NA>    population     8     4     NA NA              NA
      266           NA <NA>    population     8     5     NA NA              NA
      267           NA <NA>    population     8     6     NA NA              NA
      268           NA <NA>    population     8     7     NA NA              NA
      269           NA <NA>    population     8     8     NA NA              NA
      270           NA <NA>    population     8     9     NA NA              NA
      271           NA <NA>    population     8    10     NA NA              NA
      272           NA <NA>    population     8    11     NA NA              NA
      273           NA <NA>    population     8    12     NA NA              NA
      274           NA <NA>    population     9     1     NA NA              NA
      275           NA <NA>    population     9     2     NA NA              NA
      276           NA <NA>    population     9     3     NA NA              NA
      277           NA <NA>    population     9     4     NA NA              NA
      278           NA <NA>    population     9     5     NA NA              NA
      279           NA <NA>    population     9     6     NA NA              NA
      280           NA <NA>    population     9     7     NA NA              NA
      281           NA <NA>    population     9     8     NA NA              NA
      282           NA <NA>    population     9     9     NA NA              NA
      283           NA <NA>    population     9    10     NA NA              NA
      284           NA <NA>    population     9    11     NA NA              NA
      285           NA <NA>    population     9    12     NA NA              NA
      286           NA <NA>    population    10     1     NA NA              NA
      287           NA <NA>    population    10     2     NA NA              NA
      288           NA <NA>    population    10     3     NA NA              NA
      289           NA <NA>    population    10     4     NA NA              NA
      290           NA <NA>    population    10     5     NA NA              NA
      291           NA <NA>    population    10     6     NA NA              NA
      292           NA <NA>    population    10     7     NA NA              NA
      293           NA <NA>    population    10     8     NA NA              NA
      294           NA <NA>    population    10     9     NA NA              NA
      295           NA <NA>    population    10    10     NA NA              NA
      296           NA <NA>    population    10    11     NA NA              NA
      297           NA <NA>    population    10    12     NA NA              NA
      298           NA <NA>    population    11     1     NA NA              NA
      299           NA <NA>    population    11     2     NA NA              NA
      300           NA <NA>    population    11     3     NA NA              NA
      301           NA <NA>    population    11     4     NA NA              NA
      302           NA <NA>    population    11     5     NA NA              NA
      303           NA <NA>    population    11     6     NA NA              NA
      304           NA <NA>    population    11     7     NA NA              NA
      305           NA <NA>    population    11     8     NA NA              NA
      306           NA <NA>    population    11     9     NA NA              NA
      307           NA <NA>    population    11    10     NA NA              NA
      308           NA <NA>    population    11    11     NA NA              NA
      309           NA <NA>    population    11    12     NA NA              NA
      310           NA <NA>    population    12     1     NA NA              NA
      311           NA <NA>    population    12     2     NA NA              NA
      312           NA <NA>    population    12     3     NA NA              NA
      313           NA <NA>    population    12     4     NA NA              NA
      314           NA <NA>    population    12     5     NA NA              NA
      315           NA <NA>    population    12     6     NA NA              NA
      316           NA <NA>    population    12     7     NA NA              NA
      317           NA <NA>    population    12     8     NA NA              NA
      318           NA <NA>    population    12     9     NA NA              NA
      319           NA <NA>    population    12    10     NA NA              NA
      320           NA <NA>    population    12    11     NA NA              NA
          estimation_type  distribution fitted_uncertainty input_type  lpdf log_sd
          <chr>            <chr>        <chr>              <chr>      <dbl>  <dbl>
        1 fixed_effects    <NA>         <NA>               <NA>       NA     NA
        2 fixed_effects    <NA>         <NA>               <NA>       NA     NA
        3 fixed_effects    <NA>         <NA>               <NA>       NA     NA
        4 fixed_effects    <NA>         <NA>               <NA>       NA     NA
        5 not_estimated    <NA>         <NA>               <NA>       NA     NA
        6 fixed_effects    <NA>         <NA>               <NA>       NA     NA
        7 fixed_effects    <NA>         <NA>               <NA>       NA     NA
        8 fixed_effects    <NA>         <NA>               <NA>       NA     NA
        9 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       10 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       11 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       12 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       13 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       14 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       15 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       16 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       17 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       18 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       19 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       20 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       21 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       22 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       23 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       24 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       25 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       26 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       27 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       28 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       29 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       30 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       31 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       32 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       33 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       34 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       35 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       36 not_estimated    <NA>         <NA>               <NA>       NA     NA
       37 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       38 not_estimated    <NA>         <NA>               <NA>       NA     NA
       39 not_estimated    <NA>         <NA>               <NA>       NA     NA
       40 not_estimated    <NA>         <NA>               <NA>       NA     NA
       41 not_estimated    <NA>         <NA>               <NA>       NA     NA
       42 not_estimated    <NA>         <NA>               <NA>       NA     NA
       43 not_estimated    <NA>         <NA>               <NA>       NA     NA
       44 not_estimated    <NA>         <NA>               <NA>       NA     NA
       45 not_estimated    <NA>         <NA>               <NA>       NA     NA
       46 not_estimated    <NA>         <NA>               <NA>       NA     NA
       47 not_estimated    <NA>         <NA>               <NA>       NA     NA
       48 not_estimated    <NA>         <NA>               <NA>       NA     NA
       49 not_estimated    <NA>         <NA>               <NA>       NA     NA
       50 not_estimated    <NA>         <NA>               <NA>       NA     NA
       51 not_estimated    <NA>         <NA>               <NA>       NA     NA
       52 not_estimated    <NA>         <NA>               <NA>       NA     NA
       53 not_estimated    <NA>         <NA>               <NA>       NA     NA
       54 not_estimated    <NA>         <NA>               <NA>       NA     NA
       55 not_estimated    <NA>         <NA>               <NA>       NA     NA
       56 not_estimated    <NA>         <NA>               <NA>       NA     NA
       57 not_estimated    <NA>         <NA>               <NA>       NA     NA
       58 not_estimated    <NA>         <NA>               <NA>       NA     NA
       59 not_estimated    <NA>         <NA>               <NA>       NA     NA
       60 not_estimated    <NA>         <NA>               <NA>       NA     NA
       61 not_estimated    <NA>         <NA>               <NA>       NA     NA
       62 not_estimated    <NA>         <NA>               <NA>       NA     NA
       63 not_estimated    <NA>         <NA>               <NA>       NA     NA
       64 not_estimated    <NA>         <NA>               <NA>       NA     NA
       65 not_estimated    <NA>         <NA>               <NA>       NA     NA
       66 not_estimated    <NA>         <NA>               <NA>       NA     NA
       67 not_estimated    <NA>         <NA>               <NA>       NA     NA
       68 fixed_effects    <NA>         <NA>               <NA>       NA     NA
       69 not_estimated    <NA>         <NA>               <NA>       NA     NA
       70 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       71 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       72 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       73 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       74 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       75 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       76 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       77 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       78 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       79 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       80 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       81 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       82 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       83 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       84 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       85 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       86 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       87 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       88 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       89 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       90 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       91 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       92 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       93 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       94 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       95 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       96 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       97 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       98 random_effects   <NA>         <NA>               <NA>       -8.15  -1.13
       99 fixed_effects    normal       <NA>               <NA>       NA     NA
      100 not_estimated    <NA>         <NA>               <NA>       NA     NA
      101 not_estimated    <NA>         <NA>               <NA>       NA     NA
      102 not_estimated    <NA>         <NA>               <NA>       NA     NA
      103 fixed_effects    <NA>         <NA>               <NA>       NA     NA
      104 fixed_effects    <NA>         <NA>               <NA>       NA     NA
      105 fixed_effects    <NA>         <NA>               <NA>       NA     NA
      106 fixed_effects    <NA>         <NA>               <NA>       NA     NA
      107 fixed_effects    <NA>         <NA>               <NA>       NA     NA
      108 fixed_effects    <NA>         <NA>               <NA>       NA     NA
      109 fixed_effects    <NA>         <NA>               <NA>       NA     NA
      110 fixed_effects    <NA>         <NA>               <NA>       NA     NA
      111 fixed_effects    <NA>         <NA>               <NA>       NA     NA
      112 fixed_effects    <NA>         <NA>               <NA>       NA     NA
      113 fixed_effects    <NA>         <NA>               <NA>       NA     NA
      114 fixed_effects    <NA>         <NA>               <NA>       NA     NA
      115 not_estimated    <NA>         <NA>               <NA>       NA     NA
      116 derived_quantity <NA>         <NA>               <NA>       NA     NA
      117 derived_quantity <NA>         <NA>               <NA>       NA     NA
      118 derived_quantity <NA>         <NA>               <NA>       NA     NA
      119 derived_quantity <NA>         <NA>               <NA>       NA     NA
      120 derived_quantity <NA>         <NA>               <NA>       NA     NA
      121 derived_quantity <NA>         <NA>               <NA>       NA     NA
      122 derived_quantity <NA>         <NA>               <NA>       NA     NA
      123 derived_quantity <NA>         <NA>               <NA>       NA     NA
      124 derived_quantity <NA>         <NA>               <NA>       NA     NA
      125 derived_quantity <NA>         <NA>               <NA>       NA     NA
      126 derived_quantity <NA>         <NA>               <NA>       NA     NA
      127 derived_quantity <NA>         <NA>               <NA>       NA     NA
      128 derived_quantity <NA>         <NA>               <NA>       NA     NA
      129 derived_quantity <NA>         <NA>               <NA>       NA     NA
      130 derived_quantity <NA>         <NA>               <NA>       NA     NA
      131 derived_quantity <NA>         <NA>               <NA>       NA     NA
      132 derived_quantity <NA>         <NA>               <NA>       NA     NA
      133 derived_quantity <NA>         <NA>               <NA>       NA     NA
      134 derived_quantity <NA>         <NA>               <NA>       NA     NA
      135 derived_quantity <NA>         <NA>               <NA>       NA     NA
      136 derived_quantity <NA>         <NA>               <NA>       NA     NA
      137 derived_quantity <NA>         <NA>               <NA>       NA     NA
      138 derived_quantity <NA>         <NA>               <NA>       NA     NA
      139 derived_quantity <NA>         <NA>               <NA>       NA     NA
      140 derived_quantity <NA>         <NA>               <NA>       NA     NA
      141 derived_quantity <NA>         <NA>               <NA>       NA     NA
      142 derived_quantity <NA>         <NA>               <NA>       NA     NA
      143 derived_quantity <NA>         <NA>               <NA>       NA     NA
      144 derived_quantity <NA>         <NA>               <NA>       NA     NA
      145 derived_quantity <NA>         <NA>               <NA>       NA     NA
      146 derived_quantity <NA>         <NA>               <NA>       NA     NA
      147 derived_quantity <NA>         <NA>               <NA>       NA     NA
      148 derived_quantity <NA>         <NA>               <NA>       NA     NA
      149 derived_quantity <NA>         <NA>               <NA>       NA     NA
      150 derived_quantity <NA>         <NA>               <NA>       NA     NA
      151 derived_quantity <NA>         <NA>               <NA>       NA     NA
      152 derived_quantity <NA>         <NA>               <NA>       NA     NA
      153 derived_quantity <NA>         <NA>               <NA>       NA     NA
      154 derived_quantity <NA>         <NA>               <NA>       NA     NA
      155 derived_quantity <NA>         <NA>               <NA>       NA     NA
      156 derived_quantity <NA>         <NA>               <NA>       NA     NA
      157 derived_quantity <NA>         <NA>               <NA>       NA     NA
      158 derived_quantity <NA>         <NA>               <NA>       NA     NA
      159 derived_quantity <NA>         <NA>               <NA>       NA     NA
      160 derived_quantity <NA>         <NA>               <NA>       NA     NA
      161 derived_quantity <NA>         <NA>               <NA>       NA     NA
      162 derived_quantity <NA>         <NA>               <NA>       NA     NA
      163 derived_quantity <NA>         <NA>               <NA>       NA     NA
      164 derived_quantity <NA>         <NA>               <NA>       NA     NA
      165 derived_quantity <NA>         <NA>               <NA>       NA     NA
      166 derived_quantity <NA>         <NA>               <NA>       NA     NA
      167 derived_quantity <NA>         <NA>               <NA>       NA     NA
      168 derived_quantity <NA>         <NA>               <NA>       NA     NA
      169 derived_quantity <NA>         <NA>               <NA>       NA     NA
      170 derived_quantity <NA>         <NA>               <NA>       NA     NA
      171 derived_quantity <NA>         <NA>               <NA>       NA     NA
      172 derived_quantity <NA>         <NA>               <NA>       NA     NA
      173 derived_quantity <NA>         <NA>               <NA>       NA     NA
      174 derived_quantity <NA>         <NA>               <NA>       NA     NA
      175 derived_quantity <NA>         <NA>               <NA>       NA     NA
      176 derived_quantity <NA>         <NA>               <NA>       NA     NA
      177 derived_quantity <NA>         <NA>               <NA>       NA     NA
      178 derived_quantity <NA>         <NA>               <NA>       NA     NA
      179 derived_quantity <NA>         <NA>               <NA>       NA     NA
      180 derived_quantity <NA>         <NA>               <NA>       NA     NA
      181 derived_quantity <NA>         <NA>               <NA>       NA     NA
      182 derived_quantity <NA>         <NA>               <NA>       NA     NA
      183 derived_quantity <NA>         <NA>               <NA>       NA     NA
      184 derived_quantity <NA>         <NA>               <NA>       NA     NA
      185 derived_quantity <NA>         <NA>               <NA>       NA     NA
      186 derived_quantity <NA>         <NA>               <NA>       NA     NA
      187 derived_quantity <NA>         <NA>               <NA>       NA     NA
      188 derived_quantity <NA>         <NA>               <NA>       NA     NA
      189 derived_quantity <NA>         <NA>               <NA>       NA     NA
      190 derived_quantity <NA>         <NA>               <NA>       NA     NA
      191 derived_quantity <NA>         <NA>               <NA>       NA     NA
      192 derived_quantity <NA>         <NA>               <NA>       NA     NA
      193 derived_quantity <NA>         <NA>               <NA>       NA     NA
      194 derived_quantity <NA>         <NA>               <NA>       NA     NA
      195 derived_quantity <NA>         <NA>               <NA>       NA     NA
      196 derived_quantity <NA>         <NA>               <NA>       NA     NA
      197 derived_quantity <NA>         <NA>               <NA>       NA     NA
      198 derived_quantity <NA>         <NA>               <NA>       NA     NA
      199 derived_quantity <NA>         <NA>               <NA>       NA     NA
      200 derived_quantity <NA>         <NA>               <NA>       NA     NA
      201 derived_quantity <NA>         <NA>               <NA>       NA     NA
      202 derived_quantity <NA>         <NA>               <NA>       NA     NA
      203 derived_quantity <NA>         <NA>               <NA>       NA     NA
      204 derived_quantity <NA>         <NA>               <NA>       NA     NA
      205 derived_quantity <NA>         <NA>               <NA>       NA     NA
      206 derived_quantity <NA>         <NA>               <NA>       NA     NA
      207 derived_quantity <NA>         <NA>               <NA>       NA     NA
      208 derived_quantity <NA>         <NA>               <NA>       NA     NA
      209 derived_quantity <NA>         <NA>               <NA>       NA     NA
      210 derived_quantity <NA>         <NA>               <NA>       NA     NA
      211 derived_quantity <NA>         <NA>               <NA>       NA     NA
      212 derived_quantity <NA>         <NA>               <NA>       NA     NA
      213 derived_quantity <NA>         <NA>               <NA>       NA     NA
      214 derived_quantity <NA>         <NA>               <NA>       NA     NA
      215 derived_quantity <NA>         <NA>               <NA>       NA     NA
      216 derived_quantity <NA>         <NA>               <NA>       NA     NA
      217 derived_quantity <NA>         <NA>               <NA>       NA     NA
      218 derived_quantity <NA>         <NA>               <NA>       NA     NA
      219 derived_quantity <NA>         <NA>               <NA>       NA     NA
      220 derived_quantity <NA>         <NA>               <NA>       NA     NA
      221 derived_quantity <NA>         <NA>               <NA>       NA     NA
      222 derived_quantity <NA>         <NA>               <NA>       NA     NA
      223 derived_quantity <NA>         <NA>               <NA>       NA     NA
      224 derived_quantity <NA>         <NA>               <NA>       NA     NA
      225 derived_quantity <NA>         <NA>               <NA>       NA     NA
      226 derived_quantity <NA>         <NA>               <NA>       NA     NA
      227 derived_quantity <NA>         <NA>               <NA>       NA     NA
      228 derived_quantity <NA>         <NA>               <NA>       NA     NA
      229 derived_quantity <NA>         <NA>               <NA>       NA     NA
      230 derived_quantity <NA>         <NA>               <NA>       NA     NA
      231 derived_quantity <NA>         <NA>               <NA>       NA     NA
      232 derived_quantity <NA>         <NA>               <NA>       NA     NA
      233 derived_quantity <NA>         <NA>               <NA>       NA     NA
      234 derived_quantity <NA>         <NA>               <NA>       NA     NA
      235 derived_quantity <NA>         <NA>               <NA>       NA     NA
      236 derived_quantity <NA>         <NA>               <NA>       NA     NA
      237 derived_quantity <NA>         <NA>               <NA>       NA     NA
      238 derived_quantity <NA>         <NA>               <NA>       NA     NA
      239 derived_quantity <NA>         <NA>               <NA>       NA     NA
      240 derived_quantity <NA>         <NA>               <NA>       NA     NA
      241 derived_quantity <NA>         <NA>               <NA>       NA     NA
      242 derived_quantity <NA>         <NA>               <NA>       NA     NA
      243 derived_quantity <NA>         <NA>               <NA>       NA     NA
      244 derived_quantity <NA>         <NA>               <NA>       NA     NA
      245 derived_quantity <NA>         <NA>               <NA>       NA     NA
      246 derived_quantity <NA>         <NA>               <NA>       NA     NA
      247 derived_quantity <NA>         <NA>               <NA>       NA     NA
      248 derived_quantity <NA>         <NA>               <NA>       NA     NA
      249 derived_quantity <NA>         <NA>               <NA>       NA     NA
      250 derived_quantity <NA>         <NA>               <NA>       NA     NA
      251 derived_quantity <NA>         <NA>               <NA>       NA     NA
      252 derived_quantity <NA>         <NA>               <NA>       NA     NA
      253 derived_quantity <NA>         <NA>               <NA>       NA     NA
      254 derived_quantity <NA>         <NA>               <NA>       NA     NA
      255 derived_quantity <NA>         <NA>               <NA>       NA     NA
      256 derived_quantity <NA>         <NA>               <NA>       NA     NA
      257 derived_quantity <NA>         <NA>               <NA>       NA     NA
      258 derived_quantity <NA>         <NA>               <NA>       NA     NA
      259 derived_quantity <NA>         <NA>               <NA>       NA     NA
      260 derived_quantity <NA>         <NA>               <NA>       NA     NA
      261 derived_quantity <NA>         <NA>               <NA>       NA     NA
      262 derived_quantity <NA>         <NA>               <NA>       NA     NA
      263 derived_quantity <NA>         <NA>               <NA>       NA     NA
      264 derived_quantity <NA>         <NA>               <NA>       NA     NA
      265 derived_quantity <NA>         <NA>               <NA>       NA     NA
      266 derived_quantity <NA>         <NA>               <NA>       NA     NA
      267 derived_quantity <NA>         <NA>               <NA>       NA     NA
      268 derived_quantity <NA>         <NA>               <NA>       NA     NA
      269 derived_quantity <NA>         <NA>               <NA>       NA     NA
      270 derived_quantity <NA>         <NA>               <NA>       NA     NA
      271 derived_quantity <NA>         <NA>               <NA>       NA     NA
      272 derived_quantity <NA>         <NA>               <NA>       NA     NA
      273 derived_quantity <NA>         <NA>               <NA>       NA     NA
      274 derived_quantity <NA>         <NA>               <NA>       NA     NA
      275 derived_quantity <NA>         <NA>               <NA>       NA     NA
      276 derived_quantity <NA>         <NA>               <NA>       NA     NA
      277 derived_quantity <NA>         <NA>               <NA>       NA     NA
      278 derived_quantity <NA>         <NA>               <NA>       NA     NA
      279 derived_quantity <NA>         <NA>               <NA>       NA     NA
      280 derived_quantity <NA>         <NA>               <NA>       NA     NA
      281 derived_quantity <NA>         <NA>               <NA>       NA     NA
      282 derived_quantity <NA>         <NA>               <NA>       NA     NA
      283 derived_quantity <NA>         <NA>               <NA>       NA     NA
      284 derived_quantity <NA>         <NA>               <NA>       NA     NA
      285 derived_quantity <NA>         <NA>               <NA>       NA     NA
      286 derived_quantity <NA>         <NA>               <NA>       NA     NA
      287 derived_quantity <NA>         <NA>               <NA>       NA     NA
      288 derived_quantity <NA>         <NA>               <NA>       NA     NA
      289 derived_quantity <NA>         <NA>               <NA>       NA     NA
      290 derived_quantity <NA>         <NA>               <NA>       NA     NA
      291 derived_quantity <NA>         <NA>               <NA>       NA     NA
      292 derived_quantity <NA>         <NA>               <NA>       NA     NA
      293 derived_quantity <NA>         <NA>               <NA>       NA     NA
      294 derived_quantity <NA>         <NA>               <NA>       NA     NA
      295 derived_quantity <NA>         <NA>               <NA>       NA     NA
      296 derived_quantity <NA>         <NA>               <NA>       NA     NA
      297 derived_quantity <NA>         <NA>               <NA>       NA     NA
      298 derived_quantity <NA>         <NA>               <NA>       NA     NA
      299 derived_quantity <NA>         <NA>               <NA>       NA     NA
      300 derived_quantity <NA>         <NA>               <NA>       NA     NA
      301 derived_quantity <NA>         <NA>               <NA>       NA     NA
      302 derived_quantity <NA>         <NA>               <NA>       NA     NA
      303 derived_quantity <NA>         <NA>               <NA>       NA     NA
      304 derived_quantity <NA>         <NA>               <NA>       NA     NA
      305 derived_quantity <NA>         <NA>               <NA>       NA     NA
      306 derived_quantity <NA>         <NA>               <NA>       NA     NA
      307 derived_quantity <NA>         <NA>               <NA>       NA     NA
      308 derived_quantity <NA>         <NA>               <NA>       NA     NA
      309 derived_quantity <NA>         <NA>               <NA>       NA     NA
      310 derived_quantity <NA>         <NA>               <NA>       NA     NA
      311 derived_quantity <NA>         <NA>               <NA>       NA     NA
      312 derived_quantity <NA>         <NA>               <NA>       NA     NA
      313 derived_quantity <NA>         <NA>               <NA>       NA     NA
      314 derived_quantity <NA>         <NA>               <NA>       NA     NA
      315 derived_quantity <NA>         <NA>               <NA>       NA     NA
      316 derived_quantity <NA>         <NA>               <NA>       NA     NA
      317 derived_quantity <NA>         <NA>               <NA>       NA     NA
      318 derived_quantity <NA>         <NA>               <NA>       NA     NA
      319 derived_quantity <NA>         <NA>               <NA>       NA     NA
      320 derived_quantity <NA>         <NA>               <NA>       NA     NA
      # i 13,289 more rows

