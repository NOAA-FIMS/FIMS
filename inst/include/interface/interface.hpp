/**
 * @file interface.hpp
 * @brief An interface to the modeling platforms, e.g., TMB.
 * @copyright This file is part of the NOAA, National Marine Fisheries Service
 * Fisheries Integrated Modeling System project. See LICENSE in the source
 * folder for reuse information.
 */

#ifndef FIMS_INTERFACE_HPP
#define FIMS_INTERFACE_HPP

/*
 * @brief Interface file. Uses pre-processing macros
 * to interface with multiple modeling platforms.
 */

// traits for interfacing with TMB

#ifdef TMB_MODEL

// use isnan macro in math.h instead of TMB's isnan for fixing the r-cmd-check
// issue
#include <math.h>

#include "TMB/TMB.h"
#include <stdexcept>
#include <string>
#include <vector>

// define REPORT, ADREPORT, and SIMULATE
// F is nullptr when the model is evaluated outside of a TMB call, e.g., by
// get_output(), and then there is no TMB object to report or simulate into.
#define FIMS_REPORT_F(name, F)                                         \
  if (isDouble<Type>::value && F != nullptr &&                         \
      F->current_parallel_region < static_cast<Type>(0)) {             \
    Rf_defineVar(Rf_install(#name), PROTECT(asSEXP(name)), F->report); \
    UNPROTECT(1);                                                      \
  }

#define FIMS_REPORT_F_(name, obj, F)                                 \
  if (isDouble<Type>::value && F != nullptr &&                       \
      F->current_parallel_region < static_cast<Type>(0)) {           \
    Rf_defineVar(Rf_install(name), PROTECT(asSEXP(obj)), F->report); \
    UNPROTECT(1);                                                    \
  }

/** @brief Report a numeric vector with an R names attribute. */
template <typename Vector>
void fims_report_named_vector(const char* name, const Vector& values,
                              const std::vector<std::string>& names,
                              SEXP report) {
  if (static_cast<size_t>(values.size()) != names.size()) {
    throw std::invalid_argument(
        "NLL values and names must have equal lengths.");
  }
  SEXP result = PROTECT(asSEXP(values));
  SEXP labels = PROTECT(Rf_allocVector(STRSXP, names.size()));
  for (size_t i = 0; i < names.size(); ++i) {
    SET_STRING_ELT(labels, i, Rf_mkCharCE(names[i].c_str(), CE_UTF8));
  }
  Rf_setAttrib(result, R_NamesSymbol, labels);
  Rf_defineVar(Rf_install(name), result, report);
  UNPROTECT(2);
}

#define FIMS_REPORT_NAMED_F(name, names, F)                  \
  if (isDouble<Type>::value && F != nullptr &&               \
      F->current_parallel_region < static_cast<Type>(0)) {   \
    fims_report_named_vector(#name, name, names, F->report); \
  }

#define ADREPORT_F(name, F) \
  if (F != nullptr) F->reportvector.push(name, #name);

template <typename Type>
vector<Type> ADREPORTvector(vector<vector<Type> > x) {
  int outer_dim = x.size();
  int dim = 0;
  for (int i = 0; i < outer_dim; i++) {
    dim += x(i).size();
  }
  vector<Type> res(dim);
  int idx = 0;
  for (int i = 0; i < outer_dim; i++) {
    int inner_dim = x(i).size();
    for (int j = 0; j < inner_dim; j++) {
      res(idx) = x(i)(j);
      idx += 1;
    }
  }
  return res;
}

#define FIMS_SIMULATE_F(F) \
  if (isDouble<Type>::value && F != nullptr && F->do_simulate)

#endif /* TMB_MODEL */

#ifndef TMB_MODEL
/**
 * @brief TMB macro that simulates data.
 */
#define FIMS_SIMULATE_F(F)
/**
 * @brief TMB macro that reports variables.
 */
#define FIMS_REPORT_F(name, F)
/**
 * @brief TMB macro that reports a named vector.
 */
#define FIMS_REPORT_NAMED_F(name, names, F)
/**
 * @brief TMB macro that reports variables and uncertainties.
 */
#define ADREPORT_F(name, F)
#endif

#endif /* FIMS_INTERFACE_HPP */
