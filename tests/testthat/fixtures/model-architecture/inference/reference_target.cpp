// Independent C++ implementation of the closed annual scientific reference.
// This fixture is compiled in a temporary directory, never into the FIMS DLL.
#include <TMB.hpp>

template<class Type>
Type objective_function<Type>::operator()() {
  DATA_VECTOR(age);
  DATA_INTEGER(biological_mode);
  DATA_IVECTOR(biological_slots);
  DATA_VECTOR(biological_parameters); // Linf,k,t0,CV,alpha,beta,l50,slope
  DATA_VECTOR(length_edges);
  DATA_SCALAR(biological_fraction);
  DATA_SCALAR(weight_reference_length);
  DATA_VECTOR(weight);
  DATA_VECTOR(maturity);
  DATA_VECTOR(selection);
  DATA_VECTOR(survey_selection);
  DATA_VECTOR(annual_f);
  DATA_SCALAR(mortality);
  DATA_SCALAR(steepness);
  DATA_SCALAR(process_sd);
  DATA_SCALAR(spawn_fraction);
  DATA_SCALAR(survey_fraction);
  DATA_INTEGER(r0_slot);
  DATA_INTEGER(q_slot);
  DATA_INTEGER(sigma_slot);
  DATA_IVECTOR(factor_kind); // 0 catch, 1 index, 2 process, 3 length counts, 4 weight, 5 maturity
  DATA_IVECTOR(factor_year); // zero-based observation/entry-year coordinate
  DATA_VECTOR(observed);
  DATA_VECTOR(sd_log);
  DATA_VECTOR(factor_length);
  DATA_VECTOR(factor_trials);
  DATA_IVECTOR(factor_age);
  DATA_MATRIX(length_counts);
  PARAMETER_VECTOR(alpha);
  PARAMETER_VECTOR(u);

  int ny = annual_f.size(), na = age.size();
  vector<Type> coefficients = biological_parameters;
  for (int j = 0; j < coefficients.size(); ++j)
    if (biological_slots(j) >= 0) coefficients(j) = exp(alpha(biological_slots(j)));
  int nl = biological_mode ? length_edges.size()-1 : 0;
  vector<Type> mean_weight_at_age = weight;
  vector<Type> mature_fraction_at_age = maturity;
  vector<Type> reproductive_output_at_age = weight * maturity;
  vector<Type> mean_length_at_age(na), sd_length_at_age(na);
  matrix<Type> probability_length(na,nl);
  if (biological_mode) {
    for (int a = 0; a < na; ++a) {
      Type mean = coefficients(0) * (Type(1)-exp(-coefficients(1)*(age(a)+biological_fraction-coefficients(2))));
      Type sd = mean * coefficients(3);
      mean_length_at_age(a) = mean; sd_length_at_age(a) = sd;
      mean_weight_at_age(a) = 0; mature_fraction_at_age(a) = 0; reproductive_output_at_age(a) = 0;
      Type previous = 0;
      for (int l = 0; l < nl; ++l) {
        Type cumulative = l==nl-1 ? Type(1) : pnorm((length_edges(l+1)-mean)/sd,Type(0),Type(1));
        Type p = cumulative-previous;
        probability_length(a,l) = p; previous = cumulative;
        Type center = (length_edges(l)+length_edges(l+1))/Type(2);
        Type w = coefficients(4)*pow(center/weight_reference_length,coefficients(5));
        Type m = Type(1)/(Type(1)+exp(-coefficients(7)*(center-coefficients(6))));
        mean_weight_at_age(a) += p*w;
        mature_fraction_at_age(a) += p*m;
        reproductive_output_at_age(a) += p*w*m;
      }
    }
  }
  vector<Type> natural_parameters = exp(alpha);
  Type R0 = natural_parameters(r0_slot), q = natural_parameters(q_slot);
  Type sigma = sigma_slot < 0 ? process_sd : natural_parameters(sigma_slot);
  matrix<Type> numbers_start(ny, na);
  numbers_start.setZero();
  for (int a = 0; a < na; ++a)
    numbers_start(0, a) = R0 * exp(-mortality * age(a));
  numbers_start(0, na-1) /= Type(1) - exp(-mortality);
  Type unfished_spawning_biomass = 0;
  for (int a = 0; a < na; ++a)
    unfished_spawning_biomass += numbers_start(0,a) *
      exp(-spawn_fraction * mortality) * reproductive_output_at_age(a);

  vector<Type> spawning_biomass(ny), catch_biomass(ny), index(ny);
  spawning_biomass.setZero(); catch_biomass.setZero(); index.setZero();
  for (int y = 0; y < ny; ++y) {
    vector<Type> survivors(na);
    for (int a = 0; a < na; ++a) {
      Type fishing = annual_f(y) * selection(a);
      Type Z = mortality + fishing;
      Type n = numbers_start(y,a);
      catch_biomass(y) += n * fishing/Z * (Type(1)-exp(-Z)) * mean_weight_at_age(a);
      spawning_biomass(y) += n * exp(-spawn_fraction*Z) * reproductive_output_at_age(a);
      index(y) += q * n * exp(-survey_fraction*Z) * mean_weight_at_age(a)*survey_selection(a);
      survivors(a) = n * exp(-Z);
    }
    if (y+1 < ny) {
      for (int a = 1; a < na; ++a) numbers_start(y+1,a) = survivors(a-1);
      numbers_start(y+1,na-1) += survivors(na-1);
      Type B = spawning_biomass(y);
      Type expected = Type(4)*steepness*R0*B /
        (unfished_spawning_biomass*(Type(1)-steepness)+(Type(5)*steepness-Type(1))*B);
      numbers_start(y+1,0) = expected * exp(u(y)-sigma*sigma/Type(2));
    }
  }
  vector<Type> factor_nll(factor_kind.size());
  Type nll = 0;
  for (int j = 0; j < factor_kind.size(); ++j) {
    int year = factor_year(j);
    if (factor_kind(j) == 5) {
      Type eta = coefficients(7)*(factor_length(j)-coefficients(6));
      factor_nll(j) = -dbinom_robust(observed(j),factor_trials(j),eta,true);
    } else if (factor_kind(j) == 4) {
      Type mu = coefficients(4)*pow(factor_length(j)/weight_reference_length,coefficients(5));
      Type meanlog = log(mu)-sd_log(j)*sd_log(j)/Type(2);
      factor_nll(j) = -dnorm(log(observed(j)),meanlog,sd_log(j),true)+log(observed(j));
    } else if (factor_kind(j) == 3) {
      Type total = 0;
      factor_nll(j) = 0;
      for (int l = 0; l < nl; ++l) {
        Type count = length_counts(j,l);
        total += count;
        factor_nll(j) += lgamma(count+Type(1));
        if (asDouble(count) > 0) factor_nll(j) -= count*log(probability_length(factor_age(j),l));
      }
      factor_nll(j) -= lgamma(total+Type(1));
    } else if (factor_kind(j) == 2) {
      factor_nll(j) = -dnorm(u(year-1), Type(0), sigma, true);
    } else {
      Type mu = factor_kind(j) == 0 ? catch_biomass(year) : index(year);
      Type meanlog = log(mu)-sd_log(j)*sd_log(j)/Type(2);
      // Normal density on log observations plus the data Jacobian log(x).
      factor_nll(j) = -dnorm(log(observed(j)), meanlog, sd_log(j), true) + log(observed(j));
    }
    nll += factor_nll(j);
  }
  vector<Type> recruitment(ny);
  for (int y = 0; y < ny; ++y) recruitment(y) = numbers_start(y,0);
  ADREPORT(unfished_spawning_biomass);
  ADREPORT(spawning_biomass);
  ADREPORT(recruitment);
  ADREPORT(catch_biomass);
  ADREPORT(index);
  REPORT(mean_weight_at_age);
  REPORT(mature_fraction_at_age);
  REPORT(reproductive_output_at_age);
  if (biological_mode) {
    REPORT(probability_length);
    REPORT(mean_length_at_age);
    REPORT(sd_length_at_age);
  }
  REPORT(recruitment);
  vector<Type> latent_deviations = u;
  REPORT(numbers_start);
  REPORT(unfished_spawning_biomass);
  REPORT(spawning_biomass);
  REPORT(catch_biomass);
  REPORT(index);
  REPORT(factor_nll);
  REPORT(natural_parameters);
  REPORT(latent_deviations);
  return nll;
}
