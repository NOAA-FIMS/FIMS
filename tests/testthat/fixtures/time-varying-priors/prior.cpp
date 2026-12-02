#define TMB_MODEL
#include "common/def.hpp"
#define TMB_CATCH catch (std::exception & excpt)
#include <TMB.hpp>
#undef error
#undef length
#include "distributions/functors/normal_lpdf.hpp"
#include "distributions/functors/lognormal_lpdf.hpp"

template <class Type>
Type objective_function<Type>::operator()() {
  DATA_VECTOR(mean);
  DATA_VECTOR(log_sd);
  DATA_INTEGER(lognormal);
  DATA_INTEGER(split);
  PARAMETER_VECTOR(x);
  fims::Vector<Type> first, second;
  for (int i = 0; i < x.size(); ++i) {
    if (split > 0 && i >= split)
      second.emplace_back(x[i]);
    else
      first.emplace_back(x[i]);
  }
  fims_distributions::NormalLPDF<Type> normal;
  fims_distributions::LogNormalLPDF<Type> log_normal;
  fims_distributions::DensityComponentBase<Type>* density =
      lognormal ? static_cast<fims_distributions::DensityComponentBase<Type>*>(
                      &log_normal)
                : static_cast<fims_distributions::DensityComponentBase<Type>*>(
                      &normal);
  density->input_type = "prior";
  density->priors = {&first};
  if (split > 0) density->priors.push_back(&second);
  density->expected_values = fims::Vector<Type>(mean);
  normal.log_sd = fims::Vector<Type>(log_sd);
  log_normal.log_sd = fims::Vector<Type>(log_sd);
  density->of = this;
  density->simulate_flag = true;
  Type result = -density->evaluate();
  vector<Type> simulated(x.size());
  for (int i = 0; i < x.size(); ++i) simulated[i] = density->get_observed(i);
  REPORT(simulated);
  return result;
}
