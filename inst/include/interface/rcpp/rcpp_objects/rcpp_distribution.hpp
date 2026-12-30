/**
 * @file rcpp_distribution.hpp
 * @brief The Rcpp interface to declare different distributions, e.g.,
 * normal and log normal. Allows for the use of methods::new() in R.
 * @copyright This file is part of the NOAA, National Marine Fisheries Service
 * Fisheries Integrated Modeling System project. See LICENSE in the source
 * folder for reuse information.
 */
#ifndef FIMS_INTERFACE_RCPP_RCPP_OBJECTS_RCPP_DISTRIBUTION_HPP
#define FIMS_INTERFACE_RCPP_RCPP_OBJECTS_RCPP_DISTRIBUTION_HPP

#include <cmath>
#include <sstream>
#include <string>
#include <utility>
#include <vector>

#include "rcpp_interface_base.hpp"
#include "../../../distributions/distributions.hpp"

/**
 * @brief Rcpp interface that serves as the parent class for Rcpp distribution
 * interfaces. This type should be inherited and not called from R directly.
 */
class DistributionsInterfaceBase : public FIMSRcppInterfaceBase {
 public:
  /**
   * @brief The static ID of the DistributionsInterfaceBase object.
   */
  static uint32_t id_g;
  /**
   * @brief The local ID of the DistributionsInterfaceBase object.
   */
  uint32_t id_m;
  /**
   * @brief The unique ID for the variable map that points to a fims::Vector.
   */
  std::shared_ptr<std::vector<uint32_t>> key_m;
  /**
   * @brief The type of density input. The options are prior, re, or data.
   */
  SharedString input_type_m;
  /**
   * @brief Control flag indicating whether to use the expected mean in the
   * distribution calculations.
   *
   * This shared string member serves as a boolean flag (i.e., "yes" or "no")
   * that determines whether the distribution should use the `expected_mean`
   * vector or other expected values (e.g., from data or random effects) when
   * computing the expected value in the likelihood calculations.
   *
   * When set to "no" (default), the distribution uses expected values based on
   * the `input_type` setting (data expected values for "data", random effects
   * expected values for "random_effects", or standard expected values
   * otherwise).
   *
   * When set to "yes" (typically by calling `set_distribution_mean()`), the
   * distribution overrides the default expected value source and uses the
   * `expected_mean` vector instead. This is useful for setting a fixed mean
   * value for the distribution that doesn't depend on other model components.
   *
   * @see set_distribution_mean() for the method that sets this flag to "yes".
   * @see DensityComponentBase::get_expected() in density_components_base.hpp
   * for the implementation that checks this flag.
   */
  SharedString use_mean_m = fims::to_string("no");
  /**
   * @brief The map associating the ID of the DistributionsInterfaceBase to the
     DistributionsInterfaceBase objects. This is a live object, which is an
     object that has been created and lives in memory.
   */
  static std::map<uint32_t, std::shared_ptr<DistributionsInterfaceBase>>
      live_objects;
  /**
   * @brief The ID of the observed data object, which is set to -999.
   */
  SharedInt interface_observed_data_id_m = -999;

  /**
   * @brief The log probability density function value.
   */
  double lpdf_value = 0;
  /**
   * @brief The constructor.
   */
  DistributionsInterfaceBase() {
    this->key_m = std::make_shared<std::vector<uint32_t>>();
    this->id_m = DistributionsInterfaceBase::id_g++;
    /* Create instance of map: key is id and value is pointer to
    DistributionsInterfaceBase */
    // DistributionsInterfaceBase::live_objects[this->id_m] = this;
  }

  /**
   * @brief Construct a new Distributions Interface Base object
   *
   * @param other
   */
  DistributionsInterfaceBase(const DistributionsInterfaceBase &other)
      : id_m(other.id_m),
        key_m(other.key_m),
        input_type_m(other.input_type_m),
        use_mean_m(other.use_mean_m),
        interface_observed_data_id_m(other.interface_observed_data_id_m) {}

  /**
   * @brief The destructor.
   */
  virtual ~DistributionsInterfaceBase() {}

  /**
   * @brief Get the ID for the child distribution interface objects to inherit.
   */
  virtual uint32_t get_id() = 0;

  /**
   * @brief Sets pointers for data observations, random effects, or priors.
   *
   * @param input_type String that sets whether the distribution type is for
   * priors, random effects, or data.
   * @param ids Vector of unique ids for each linked parameter(s), derived
   * value(s), or observed data vector.
   */
  virtual bool set_distribution_links(std::string input_type,
                                      Rcpp::IntegerVector ids) {
    return false;
  }

  /**
   * @brief Set the expected mean value for the distribution.
   *
   * This virtual function provides an interface for setting a fixed mean value
   * for distribution objects. When overridden in derived classes, this method
   * typically stores the provided mean value as a fixed effect parameter and
   * marks the distribution to use the mean in its calculations.
   *
   * The base class implementation returns false to indicate the operation is
   * not supported. Derived classes that support mean specification should
   * override this method to implement the actual functionality.
   *
   * @param input_value The numeric value to set as the distribution's expected
   * mean. This value will be treated as a fixed effect parameter (not
   * estimated) in derived class implementations.
   *
   * @return bool Returns true if the mean was successfully set, false
   * otherwise. The base class implementation always returns false to indicate
   * the operation is not supported by default.
   *
   * @see DnormDistributionsInterface::set_distribution_mean for an example
   * implementation that sets the mean as a fixed effect parameter.
   */
  virtual bool set_distribution_mean(double input_value) { return false; }

  /**
   * @brief Set the unique ID for the observed data object.
   *
   * @param observed_data_id Unique ID for the Observed Age Comp Data
   * object
   */
  virtual bool set_observed_data(int observed_data_id) { return false; }

  /**
   * @brief A method for each child distribution interface object to inherit so
   * each distribution can have an evaluate() function.
   */
  virtual double evaluate() = 0;

  /**
   * @brief Writes the parameters of a distribution as a JSON "parameters"
   * member, in the same shape the modules use, so each element keeps its
   * parameter id in the model output.
   *
   * @details Each distribution passes the parameter vectors it owns, e.g.,
   * `{{"log_sd", &this->log_sd}}`, so any process that uses the distribution
   * reports its parameters, and a distribution with other parameters only
   * needs to add them to its list. Empty vectors are skipped because the
   * VariableVector stream operator does not handle a size of zero.
   *
   * @param parameters Pairs of parameter names and pointers to the vectors.
   * @return The JSON member followed by a comma and a newline, or an empty
   * string when no vector has elements.
   */
  std::string parameters_to_json(
      const std::vector<std::pair<std::string, VariableVector *>> &parameters) {
    std::vector<std::string> entries;
    for (const auto &parameter : parameters) {
      VariableVector *values = parameter.second;
      if (values == nullptr || values->size() == 0) {
        continue;
      }
      std::stringstream entry;
      entry << "{\n";
      entry << "   \"name\": \"" << parameter.first << "\",\n";
      entry << "   \"id\": " << values->id_m << ",\n";
      entry << "   \"type\": \"vector\",\n";
      entry << "   \"dimensionality\": {\n";
      entry << "    \"header\": [null],\n";
      entry << "    \"dimensions\": [" << values->size() << "]\n";
      entry << "   },\n";
      entry << "   \"values\": " << *values << "\n";
      entry << "  }";
      entries.push_back(entry.str());
    }
    if (entries.empty()) {
      return "";
    }
    std::stringstream ss;
    ss << " \"parameters\": [\n";
    for (size_t i = 0; i < entries.size(); i++) {
      ss << (i == 0 ? "  " : ",\n  ") << entries[i];
    }
    ss << "\n ],\n";
    return ss.str();
  }

  /**
   * @brief Writes the ids of the vectors this distribution is linked to as a
   * JSON "linked_ids" member.
   *
   * @details The first id is the vector the distribution applies to, e.g.,
   * recruitment deviations or a fleet's expected index, so its parameters
   * can be reported under the module that owns that vector.
   *
   * @return The JSON member followed by a comma and a newline.
   */
  std::string linked_ids_to_json() {
    std::stringstream ss;
    ss << " \"linked_ids\": [";
    for (size_t i = 0; i < this->key_m->size(); i++) {
      ss << (i == 0 ? "" : ", ") << this->key_m->at(i);
    }
    ss << "],\n";
    return ss.str();
  }
};

/**
 * @brief The Rcpp interface for Dnorm to instantiate from R:
 * dnorm_ <- methods::new(DnormDistribution).
 */
class DnormDistributionsInterface : public DistributionsInterfaceBase {
 public:
  /**
   * @brief Observed data.
   */
  VariableVector observed_values;
  /**
   * @brief The expected values, which would be the mean of x for this
   * distribution.
   */
  VariableVector expected_values;
  /**
   * @brief The expected mean, which would be the mean of x for this
   * distribution.
   */
  VariableVector expected_mean;
  /**
   * @brief The uncertainty, which would be the standard deviation of x for the
   * normal distribution.
   */
  VariableVector log_sd;
  /**
   * @brief Vector that records the individual log probability function for each
   * observation.
   */
  RealVector lpdf_vec; /**< The vector*/

  /**
   * @brief The constructor.
   */
  DnormDistributionsInterface() : DistributionsInterfaceBase() {
    DistributionsInterfaceBase::live_objects[this->id_m] =
        std::make_shared<DnormDistributionsInterface>(*this);
    FIMSRcppInterfaceBase::fims_interface_objects.push_back(
        DistributionsInterfaceBase::live_objects[this->id_m]);
  }

  /**
   * @brief Construct a new Dnorm Distributions Interface object
   *
   * @param other
   */
  DnormDistributionsInterface(const DnormDistributionsInterface &other)
      : DistributionsInterfaceBase(other),
        observed_values(other.observed_values),
        expected_values(other.expected_values),
        expected_mean(other.expected_mean),
        log_sd(other.log_sd),
        lpdf_vec(other.lpdf_vec) {}

  /**
   * @brief The destructor.
   */
  virtual ~DnormDistributionsInterface() {}

  /**
   * @brief Gets the ID of the interface base object.
   * @return The ID.
   */
  virtual uint32_t get_id() { return this->id_m; }

  /**
   * @brief Set the unique ID for the observed data object.
   * @param observed_data_id Unique ID for the observed data object.
   */
  virtual bool set_observed_data(int observed_data_id) {
    this->interface_observed_data_id_m.set(observed_data_id);
    return true;
  }

  /**
   * @copydoc DistributionsInterfaceBase::set_distribution_mean
   */
  virtual bool set_distribution_mean(double input_value) {
    this->expected_mean[0].initial_value_m = input_value;
    this->expected_mean[0].estimation_type_m.set("fixed_effects");
    this->use_mean_m.set(fims::to_string("yes"));
    return true;
  }

  /**
   * @copydoc DistributionsInterfaceBase::set_distribution_links
   */
  virtual bool set_distribution_links(std::string input_type,
                                      Rcpp::IntegerVector ids) {
    this->input_type_m.set(input_type);
    this->key_m->resize(ids.size());
    for (R_xlen_t i = 0; i < ids.size(); i++) {
      this->key_m->at(i) = ids[i];
    }
    return true;
  }

  /**
   * @brief Evaluate the probability density function (pdf) for this
   * distribution.
   * @return The natural log of the pdf is returned.
   */
  virtual double evaluate() {
    fims_distributions::NormalLPDF<double> dnorm;
    dnorm.observed_values.resize(this->observed_values.size());
    dnorm.expected_values.resize(this->expected_values.size());
    dnorm.log_sd.resize(this->log_sd.size());
    dnorm.expected_mean.resize(this->expected_mean.size());
    for (size_t i = 0; i < this->observed_values.size(); i++) {
      dnorm.observed_values[i] = this->observed_values[i].initial_value_m;
    }
    for (size_t i = 0; i < this->expected_values.size(); i++) {
      dnorm.expected_values[i] = this->expected_values[i].initial_value_m;
    }
    for (size_t i = 0; i < this->log_sd.size(); i++) {
      dnorm.log_sd[i] = this->log_sd[i].initial_value_m;
    }
    for (size_t i = 0; i < this->expected_mean.size(); i++) {
      dnorm.expected_mean[i] = this->expected_mean[i].initial_value_m;
    }
    dnorm.use_mean = this->use_mean_m;
    return dnorm.evaluate();
  }

  /**
   * @brief Extracts the derived quantities from `Information` to the Rcpp
   * object, which allows the information to be passed to R.
   */
  virtual void finalize() {
    if (this->finalized) {
      // log warning that finalize has been called more than once.
      FIMS_WARNING_LOG("DnormDistribution  " + fims::to_string(this->id_m) +
                       " has been finalized already.");
    }

    this->finalized = true;  // indicate this has been called already

    std::shared_ptr<fims_info::Information<double>> info =
        fims_info::Information<double>::GetInstance();

    fims_info::Information<double>::density_components_iterator it;

    // search for density component in Information
    it = info->density_components.find(this->id_m);
    // if not found, just return
    if (it == info->density_components.end()) {
      FIMS_WARNING_LOG("DnormDistribution " + fims::to_string(this->id_m) +
                       " not found in Information.");
      return;
    } else {
      std::shared_ptr<fims_distributions::NormalLPDF<double>> dnorm =
          std::dynamic_pointer_cast<fims_distributions::NormalLPDF<double>>(
              it->second);

      this->lpdf_value = dnorm->lpdf;

      size_t n_x = dnorm->get_n_x();

      // If input log_sd is a scalar, resize to n_x and fill with the scalar
      // value
      if (this->log_sd.size() != n_x) {
        // If log_sd size == 1 (scalar), repeat the entry
        if (this->log_sd.size() == 1) {
          auto tmp = this->log_sd[0];  // copy the one log_sd param
          this->log_sd.resize(n_x);
          for (size_t i = 0; i < n_x; ++i) {
            this->log_sd[i] = tmp;  // copies all fields in Param
          }
        } else {
          // Handle error
          FIMS_WARNING_LOG(
              "log_sd size does not match number of observations and is not "
              "scalar.");
        }
      }
      for (size_t i = 0; i < n_x; i++) {
        if (this->log_sd[i].estimation_type_m.get() == "not_estimated") {
          this->log_sd[i].final_value_m = this->log_sd[i].initial_value_m;
        } else {
          this->log_sd[i].final_value_m = dnorm->log_sd.get_force_scalar(i);
        }
      }

      for (size_t i = 0; i < this->expected_mean.size(); i++) {
        if (this->expected_mean[i].estimation_type_m.get() == "not_estimated") {
          this->expected_mean[i].final_value_m =
              this->expected_mean[i].initial_value_m;
        } else {
          this->expected_mean[i].final_value_m = dnorm->expected_mean[i];
        }
      }

      this->lpdf_vec = RealVector(n_x);
      if (this->expected_values.size() == 1) {
        this->expected_values.resize(n_x);
      }
      if (this->observed_values.size() == 1) {
        this->observed_values.resize(n_x);
      }

      for (size_t i = 0; i < this->lpdf_vec.size(); i++) {
        this->lpdf_vec[i] = dnorm->lpdf_vec[i];
        this->expected_values[i].final_value_m = dnorm->get_expected(i);
        this->observed_values[i].final_value_m = dnorm->get_observed(i);
      }
    }
  }

  /**
   * @brief Converts the data to json representation for the output.
   * @return A string is returned specifying that the module_name, module_id,
   * module_type, observed_data_id, input_type, density_component, lpdf_value,
   * and specific information about the values; all formatted for a json file.
   */
  virtual std::string to_json() {
    std::stringstream ss;

    ss << "{\n";
    ss << " \"module_name\": \"density\",\n";
    ss << " \"module_id\": " << this->id_m << ",\n";
    ss << " \"module_type\": \"normal\",\n";
    ss << " \"observed_data_id\" : " << this->interface_observed_data_id_m
       << ",\n";
    ss << " \"input_type\" : \"" << this->input_type_m << "\",\n";
    ss << this->linked_ids_to_json();
    ss << this->parameters_to_json({{"log_sd", &this->log_sd}});
    ss << " \"density_component\": {\n";
    ss << "  \"lpdf_value\": " << sanitize_val(this->lpdf_value) << ",\n";
    ss << "  \"value\":[";
    if (this->lpdf_vec.size() == 0) {
      ss << "],\n";
    } else {
      for (size_t i = 0; i < this->lpdf_vec.size() - 1; i++) {
        ss << this->value_to_string(this->lpdf_vec[i]);
        ss << ", ";
      }
      ss << this->value_to_string(this->lpdf_vec[this->lpdf_vec.size() - 1]);

      ss << "],\n";
    }
    ss << "  \"expected_values\":[";
    if (this->expected_values.size() == 0) {
      ss << "],\n";
    } else {
      for (size_t i = 0; i < this->expected_values.size() - 1; i++) {
        ss << this->value_to_string(this->expected_values[i].final_value_m)
           << ", ";
      }
      ss << this->value_to_string(
          this->expected_values[this->expected_values.size() - 1]
              .final_value_m);
      ss << "],\n";
    }
    ss << "  \"log_sd_values\":[";
    if (this->log_sd.size() == 0) {
      ss << "],\n";
    } else {
      for (R_xlen_t i = 0; i < static_cast<R_xlen_t>(this->log_sd.size()) - 1;
           i++) {
        ss << this->value_to_string(this->log_sd[i].final_value_m) << ", ";
      }
      ss << this->value_to_string(
                this->log_sd[this->log_sd.size() - 1].final_value_m)
         << "],\n";
    }
    ss << "  \"observed_values\":[";
    if (this->observed_values.size() == 0) {
      ss << "]\n";
    } else {
      for (size_t i = 0; i < this->observed_values.size() - 1; i++) {
        ss << this->observed_values[i].final_value_m << ", ";
      }
      ss << this->observed_values[this->observed_values.size() - 1]
                .final_value_m
         << "]\n";
    }
    ss << " }}\n";
    return ss.str();
  }

#ifdef TMB_MODEL

  template <typename Type>
  bool add_to_fims_tmb_internal() {
    std::shared_ptr<fims_info::Information<Type>> info =
        fims_info::Information<Type>::GetInstance();

    std::shared_ptr<fims_distributions::NormalLPDF<Type>> distribution =
        std::make_shared<fims_distributions::NormalLPDF<Type>>();

    // interface to data/parameter value

    distribution->observed_data_id_m = interface_observed_data_id_m;
    std::stringstream ss;
    distribution->input_type = this->input_type_m;
    distribution->key.resize(this->key_m->size());
    for (size_t i = 0; i < this->key_m->size(); i++) {
      distribution->key[i] = this->key_m->at(i);
    }
    distribution->id = this->id_m;
    distribution->observed_values.resize(this->observed_values.size());
    for (size_t i = 0; i < this->observed_values.size(); i++) {
      distribution->observed_values[i] =
          this->observed_values[i].initial_value_m;
    }
    // set relative info
    distribution->expected_values.resize(this->expected_values.size());
    for (size_t i = 0; i < this->expected_values.size(); i++) {
      distribution->expected_values[i] =
          this->expected_values[i].initial_value_m;
    }
    distribution->log_sd.resize(this->log_sd.size());
    for (size_t i = 0; i < this->log_sd.size(); i++) {
      distribution->log_sd[i] = this->log_sd[i].initial_value_m;
      if (this->log_sd[i].estimation_type_m.get() == "fixed_effects") {
        ss.str("");
        ss << "dnorm." << this->id_m << ".log_sd." << this->log_sd[i].id_m;
        info->RegisterParameterName(ss.str());
        info->RegisterParameter(distribution->log_sd[i]);
      }
      if (this->log_sd[i].estimation_type_m.get() == "random_effects") {
        FIMS_ERROR_LOG("standard deviations cannot be set to random effects");
      }
    }
    info->variable_map[this->log_sd.id_m] = &(distribution)->log_sd;

    distribution->use_mean = this->use_mean_m.get();
    distribution->expected_mean.resize(this->expected_mean.size());
    for (size_t i = 0; i < this->expected_mean.size(); i++) {
      distribution->expected_mean[i] = this->expected_mean[i].initial_value_m;
      if (this->expected_mean[i].estimation_type_m.get() == "fixed_effects") {
        ss.str("");
        ss << "dnorm." << this->id_m << ".expected_mean."
           << this->expected_mean[i].id_m;
        info->RegisterParameterName(ss.str());
        info->RegisterParameter(distribution->expected_mean[i]);
      }
      if (this->expected_mean[i].estimation_type_m.get() == "random_effects") {
        FIMS_ERROR_LOG("expected_mean cannot be set to random effects");
      }
    }
    info->variable_map[this->expected_mean.id_m] =
        &(distribution)->expected_mean;

    info->density_components[distribution->id] = distribution;

    return true;
  }

  virtual bool add_to_fims_tmb() {
    this->add_to_fims_tmb_internal<TMB_FIMS_REAL_TYPE>();
    this->add_to_fims_tmb_internal<TMBAD_FIMS_TYPE>();

    return true;
  }

#endif
};

/**
 * @brief The Rcpp interface for Dlnorm to instantiate from R:
 * dlnorm_ <- methods::new(DlnormDistribution).
 */
class DlnormDistributionsInterface : public DistributionsInterfaceBase {
 public:
  /**
   * @brief Observed data.
   */
  VariableVector observed_values;
  /**
   * @brief The expected values, which would be the mean of log(x) for this
   * distribution.
   */
  VariableVector expected_values;
  /**
   * @brief The uncertainty, which would be the natural logarithm of the
     standard deviation (sd) of log(x) for this distribution. The natural log
     of the standard deviation is necessary because the exponential link
     function is applied to the log transformed standard deviation to insure
     standard deviation is positive.
   */
  VariableVector log_sd;
  /**
   * @brief Vector that records the individual log probability function for each
   * observation.
   */
  RealVector lpdf_vec; /**< The vector */

  /**
   * @brief The constructor.
   */
  DlnormDistributionsInterface() : DistributionsInterfaceBase() {
    DistributionsInterfaceBase::live_objects[this->id_m] =
        std::make_shared<DlnormDistributionsInterface>(*this);
    FIMSRcppInterfaceBase::fims_interface_objects.push_back(
        DistributionsInterfaceBase::live_objects[this->id_m]);
  }

  /**
   * @brief Construct a new Dlnorm Distributions Interface object
   *
   * @param other
   */
  DlnormDistributionsInterface(const DlnormDistributionsInterface &other)
      : DistributionsInterfaceBase(other),
        observed_values(other.observed_values),
        expected_values(other.expected_values),
        log_sd(other.log_sd),
        lpdf_vec(other.lpdf_vec) {}

  /**
   * @brief The destructor.
   */
  virtual ~DlnormDistributionsInterface() {}

  /**
   * @brief Gets the ID of the interface base object.
   * @return The ID.
   */
  virtual uint32_t get_id() { return this->id_m; }

  /**
   * @brief Set the unique ID for the observed data object.
   * @param observed_data_id Unique ID for the observed data object.
   */
  virtual bool set_observed_data(int observed_data_id) {
    this->interface_observed_data_id_m.set(observed_data_id);
    return true;
  }

  /**
   * @copydoc DistributionsInterfaceBase::set_distribution_links
   */
  virtual bool set_distribution_links(std::string input_type,
                                      Rcpp::IntegerVector ids) {
    this->input_type_m.set(input_type);
    this->key_m->resize(ids.size());
    for (R_xlen_t i = 0; i < ids.size(); i++) {
      this->key_m->at(i) = ids[i];
    }
    return true;
  }

  /**
   * @copydoc DnormDistributionsInterface::evaluate
   */
  virtual double evaluate() {
    fims_distributions::LogNormalLPDF<double> dlnorm;
    dlnorm.observed_values.resize(this->observed_values.size());
    dlnorm.expected_values.resize(this->expected_values.size());
    dlnorm.log_sd.resize(this->log_sd.size());
    // dlnorm.input_type = "prior";
    for (size_t i = 0; i < this->observed_values.size(); i++) {
      dlnorm.observed_values[i] = this->observed_values[i].initial_value_m;
    }
    for (size_t i = 0; i < this->expected_values.size(); i++) {
      dlnorm.expected_values[i] = this->expected_values[i].initial_value_m;
    }
    for (size_t i = 0; i < this->log_sd.size(); i++) {
      dlnorm.log_sd[i] = this->log_sd[i].initial_value_m;
    }
    return dlnorm.evaluate();
  }

  /**
   * @copydoc DnormDistributionsInterface::finalize
   */
  virtual void finalize() {
    if (this->finalized) {
      // log warning that finalize has been called more than once.
      FIMS_WARNING_LOG("LogNormalLPDF  " + fims::to_string(this->id_m) +
                       " has been finalized already.");
    }

    this->finalized = true;  // indicate this has been called already

    std::shared_ptr<fims_info::Information<double>> info =
        fims_info::Information<double>::GetInstance();

    fims_info::Information<double>::density_components_iterator it;

    // search for density component in Information
    it = info->density_components.find(this->id_m);
    // if not found, just return
    if (it == info->density_components.end()) {
      FIMS_WARNING_LOG("LogNormalLPDF " + fims::to_string(this->id_m) +
                       " not found in Information.");
      return;
    } else {
      std::shared_ptr<fims_distributions::LogNormalLPDF<double>> dlnorm =
          std::dynamic_pointer_cast<fims_distributions::LogNormalLPDF<double>>(
              it->second);

      this->lpdf_value = dlnorm->lpdf;

      size_t n_x = dlnorm->get_n_x();

      if (this->log_sd.size() != n_x) {
        // If log_sd size == 1 (scalar), repeat the entry
        if (this->log_sd.size() == 1) {
          auto tmp = this->log_sd[0];  // copy the one log_sd param
          this->log_sd.resize(n_x);
          for (size_t i = 0; i < n_x; ++i) {
            this->log_sd[i] = tmp;  // copies all fields in Param
          }
        } else {
          // Handle error
          FIMS_WARNING_LOG(
              "log_sd size does not match number of observations and is not "
              "scalar.");
        }
      }

      for (size_t i = 0; i < n_x; i++) {
        if (this->log_sd[i].estimation_type_m.get() == "not_estimated") {
          this->log_sd[i].final_value_m = this->log_sd[i].initial_value_m;
        } else {
          this->log_sd[i].final_value_m = dlnorm->log_sd.get_force_scalar(i);
        }
      }

      this->lpdf_vec = RealVector(n_x);
      if (this->expected_values.size() == 1) {
        this->expected_values.resize(n_x);
      }
      if (this->observed_values.size() == 1) {
        this->observed_values.resize(n_x);
      }
      for (size_t i = 0; i < this->lpdf_vec.size(); i++) {
        this->lpdf_vec[i] = dlnorm->lpdf_vec[i];
        this->expected_values[i].final_value_m = dlnorm->get_expected(i);
        this->observed_values[i].final_value_m = dlnorm->get_observed(i);
      }
    }
  }

  /**
   * @copydoc DnormDistributionsInterface::to_json
   */
  virtual std::string to_json() {
    std::stringstream ss;

    ss << "{\n";
    ss << " \"module_name\": \"density\",\n";
    ss << " \"module_id\": " << this->id_m << ",\n";
    ss << " \"module_type\": \"log_normal\",\n";
    ss << " \"observed_data_id\" : " << this->interface_observed_data_id_m
       << ",\n";
    ss << " \"input_type\" : \"" << this->input_type_m << "\",\n";
    ss << this->linked_ids_to_json();
    ss << this->parameters_to_json({{"log_sd", &this->log_sd}});
    ss << " \"density_component\": {\n";
    ss << "  \"lpdf_value\": " << sanitize_val(this->lpdf_value) << ",\n";
    ss << "  \"value\":[";
    if (this->lpdf_vec.size() == 0) {
      ss << "],\n";
    } else {
      for (size_t i = 0; i < this->lpdf_vec.size() - 1; i++) {
        ss << this->value_to_string(this->lpdf_vec[i]) << ", ";
      }
      ss << this->value_to_string(this->lpdf_vec[this->lpdf_vec.size() - 1]);

      ss << "],\n";
    }
    ss << "  \"expected_values\":[";
    if (this->expected_values.size() == 0) {
      ss << "],\n";
    } else {
      for (size_t i = 0; i < this->expected_values.size() - 1; i++) {
        ss << this->value_to_string(this->expected_values[i].final_value_m)
           << ", ";
      }
      ss << this->value_to_string(
          this->expected_values[this->expected_values.size() - 1]
              .final_value_m);

      ss << "],\n";
    }
    ss << "  \"log_sd_values\":[";
    if (this->log_sd.size() == 0) {
      ss << "],\n";
    } else {
      for (R_xlen_t i = 0; i < static_cast<R_xlen_t>(this->log_sd.size()) - 1;
           i++) {
        ss << this->value_to_string(this->log_sd[i].final_value_m) << ", ";
      }
      ss << this->value_to_string(
                this->log_sd[this->log_sd.size() - 1].final_value_m)
         << "],\n";
    }
    ss << "  \"observed_values\":[";
    if (this->observed_values.size() == 0) {
      ss << "]\n";
    } else {
      for (size_t i = 0; i < this->observed_values.size() - 1; i++) {
        ss << this->observed_values[i].final_value_m << ", ";
      }
      ss << this->observed_values[this->observed_values.size() - 1]
                .final_value_m
         << "]\n";
    }
    ss << " }}\n";
    return ss.str();
  }

#ifdef TMB_MODEL

  template <typename Type>
  bool add_to_fims_tmb_internal() {
    std::shared_ptr<fims_info::Information<Type>> info =
        fims_info::Information<Type>::GetInstance();

    std::shared_ptr<fims_distributions::LogNormalLPDF<Type>> distribution =
        std::make_shared<fims_distributions::LogNormalLPDF<Type>>();

    // set relative info
    distribution->id = this->id_m;
    std::stringstream ss;
    distribution->observed_data_id_m = interface_observed_data_id_m;
    distribution->input_type = this->input_type_m;
    distribution->key.resize(this->key_m->size());
    for (size_t i = 0; i < this->key_m->size(); i++) {
      distribution->key[i] = this->key_m->at(i);
    }
    distribution->observed_values.resize(this->observed_values.size());
    for (size_t i = 0; i < this->observed_values.size(); i++) {
      distribution->observed_values[i] =
          this->observed_values[i].initial_value_m;
    }
    // set relative info
    distribution->expected_values.resize(this->expected_values.size());
    for (size_t i = 0; i < this->expected_values.size(); i++) {
      distribution->expected_values[i] =
          this->expected_values[i].initial_value_m;
    }
    distribution->log_sd.resize(this->log_sd.size());
    for (size_t i = 0; i < this->log_sd.size(); i++) {
      distribution->log_sd[i] = this->log_sd[i].initial_value_m;
      if (this->log_sd[i].estimation_type_m.get() == "fixed_effects") {
        ss.str("");
        ss << "dlnorm." << this->id_m << ".log_sd." << this->log_sd[i].id_m;
        info->RegisterParameterName(ss.str());
        info->RegisterParameter(distribution->log_sd[i]);
      }
      if (this->log_sd[i].estimation_type_m.get() == "random_effects") {
        FIMS_ERROR_LOG("standard deviations cannot be set to random effects");
      }
    }
    info->variable_map[this->log_sd.id_m] = &(distribution)->log_sd;

    info->density_components[distribution->id] = distribution;

    return true;
  }

  virtual bool add_to_fims_tmb() {
    this->add_to_fims_tmb_internal<TMB_FIMS_REAL_TYPE>();
    this->add_to_fims_tmb_internal<TMBAD_FIMS_TYPE>();

    return true;
  }

#endif
};

/**
 * @brief The Rcpp interface for Dmultinom to instantiate from R:
 * dmultinom_ <- methods::new(DmultinomDistribution).
 */
class DmultinomDistributionsInterface : public DistributionsInterfaceBase {
 public:
  /**
   * @brief Observed data, which should be a vector of length K of integers.
   */
  VariableVector observed_values;
  /**
   * @brief The expected values, which should be a vector of length K where
   * each value specifies the probability of class k. Note that, unlike in R,
   * these probabilities must sum to 1.0.
   */
  VariableVector expected_values;
  /**
   * @brief The dimensions of the number of rows and columns of the
   * multivariate dataset.
   */
  RealVector dims;
  /**
   * @brief Constant added to each expected proportion, 1e-5 by default, see
   * fims_distributions::MultinomialLPMF.
   */
  RealVector offset_expected;
  /**
   * @brief Constant added to each observed proportion, 1e-5 by default, see
   * fims_distributions::MultinomialLPMF.
   */
  RealVector offset_observed;
  /**
   * @brief Vector that records the individual log probability function for each
   * observation.
   */
  RealVector lpdf_vec; /**< The vector */

  /**
   * @brief TODO: document this.
   *
   */
  SharedString notes;

  /**
   * @brief The constructor.
   */
  DmultinomDistributionsInterface() : DistributionsInterfaceBase() {
    // The same defaults as MultinomialLPMF. initialize_data_distribution()
    // reads them, so initialize_fims() and methods::new() give the same
    // offsets.
    this->offset_expected[0] = 1e-5;
    this->offset_observed[0] = 1e-5;
    DistributionsInterfaceBase::live_objects[this->id_m] =
        std::make_shared<DmultinomDistributionsInterface>(*this);
    FIMSRcppInterfaceBase::fims_interface_objects.push_back(
        DistributionsInterfaceBase::live_objects[this->id_m]);
  }

  /**
   * @brief Construct a new Dmultinom Distributions Interface object
   *
   * @param other
   */
  DmultinomDistributionsInterface(const DmultinomDistributionsInterface &other)
      : DistributionsInterfaceBase(other),
        observed_values(other.observed_values),
        expected_values(other.expected_values),
        dims(other.dims),
        offset_expected(other.offset_expected),
        offset_observed(other.offset_observed),
        lpdf_vec(other.lpdf_vec),
        notes(other.notes) {}

  /**
   * @brief The destructor.
   */
  virtual ~DmultinomDistributionsInterface() {}
  /**
   * @brief Gets the ID of the interface base object.
   * @return The ID.
   */
  virtual uint32_t get_id() { return this->id_m; }

  /**
   * @brief Set the unique ID for the observed data object.
   * @param observed_data_id Unique ID for the observed data object.
   */
  virtual bool set_observed_data(int observed_data_id) {
    this->interface_observed_data_id_m.set(observed_data_id);
    return true;
  }

  /**
   * @copydoc DistributionsInterfaceBase::set_distribution_links
   */
  virtual bool set_distribution_links(std::string input_type,
                                      Rcpp::IntegerVector ids) {
    this->input_type_m.set(input_type);
    this->key_m->resize(ids.size());
    for (R_xlen_t i = 0; i < ids.size(); i++) {
      this->key_m->at(i) = ids[i];
    }
    return true;
  }

  /**
   * @brief Set the note object
   *
   * @param note
   */
  void set_note(std::string note) { this->notes.set(note); }

  /**
   * @brief Throws if an offset is not a single finite value of 0 or more.
   * @details R checks the offsets in the formula, but not when they are set
   * on this object directly.
   * @param name The name of the offset, for the error message.
   * @param offset The offset to check.
   */
  void check_offset(const std::string &name, RealVector &offset) {
    if (offset.size() != 1 || !std::isfinite(offset[0]) || offset[0] < 0.0) {
      std::string message = "DmultinomDistribution: " + name +
                            " must be a single finite number of 0 or more.";
      FIMS_ERROR_LOG(message);
      throw std::invalid_argument(message);
    }
  }

  /**
   * @brief
   *
   * @return double
   */
  virtual double evaluate() {
    this->check_offset("offset_expected", this->offset_expected);
    this->check_offset("offset_observed", this->offset_observed);
    fims_distributions::MultinomialLPMF<double> dmultinom;
    // Declare TMBVector in this scope
    dmultinom.observed_values.resize(this->observed_values.size());
    dmultinom.expected_values.resize(this->expected_values.size());
    for (size_t i = 0; i < observed_values.size(); i++) {
      dmultinom.observed_values[i] = this->observed_values[i].initial_value_m;
    }
    for (size_t i = 0; i < expected_values.size(); i++) {
      dmultinom.expected_values[i] = this->expected_values[i].initial_value_m;
    }
    dmultinom.dims.resize(2);
    dmultinom.dims[0] = this->dims[0];
    dmultinom.dims[1] = this->dims[1];
    dmultinom.offset_expected = this->offset_expected[0];
    dmultinom.offset_observed = this->offset_observed[0];
    return dmultinom.evaluate();
  }

  /**
   * @copydoc DnormDistributionsInterface::finalize
   */
  void finalize() {
    if (this->finalized) {
      // log warning that finalize has been called more than once.
      FIMS_WARNING_LOG("DmultinomDistributions  " +
                       fims::to_string(this->id_m) +
                       " has been finalized already.");
    }

    this->finalized = true;  // indicate this has been called already

    std::shared_ptr<fims_info::Information<double>> info =
        fims_info::Information<double>::GetInstance();

    fims_info::Information<double>::density_components_iterator it;

    // search for density component in Information
    it = info->density_components.find(this->id_m);
    // if not found, just return
    if (it == info->density_components.end()) {
      FIMS_WARNING_LOG("DmultinomDistributions " + fims::to_string(this->id_m) +
                       " not found in Information.");
      return;
    } else {
      std::shared_ptr<fims_distributions::MultinomialLPMF<double>> dmultinom =
          std::dynamic_pointer_cast<
              fims_distributions::MultinomialLPMF<double>>(it->second);

      this->lpdf_value = dmultinom->lpdf;

      size_t n_x = dmultinom->lpdf_vec.size();
      this->lpdf_vec = Rcpp::NumericVector(n_x);
      if (this->expected_values.size() != n_x) {
        this->expected_values.resize(n_x);
      }
      if (this->observed_values.size() != n_x) {
        this->observed_values.resize(n_x);
      }
      for (size_t i = 0; i < this->lpdf_vec.size(); i++) {
        this->lpdf_vec[i] = dmultinom->lpdf_vec[i];
        this->expected_values[i].final_value_m = dmultinom->get_expected(i);
        if (dmultinom->input_type != "data") {
          this->observed_values[i].final_value_m = dmultinom->get_observed(i);
        }
      }
      if (dmultinom->input_type == "data") {
        dims.resize(2);
        dims[0] = dmultinom->dims[0];
        dims[1] = dmultinom->dims[1];
        for (size_t i = 0; i < dims[0]; i++) {
          for (size_t j = 0; j < dims[1]; j++) {
            size_t idx = (i * dims[1]) + j;
            this->observed_values[idx].final_value_m = dmultinom->get_observed(
                static_cast<size_t>(i), static_cast<size_t>(j));
          }
        }
      }
    }
  }

  /**
   * @copydoc DnormDistributionsInterface::to_json
   */
  virtual std::string to_json() {
    std::stringstream ss;

    ss << "{\n";
    ss << " \"module_name\": \"density\",\n";
    ss << " \"module_id\": " << this->id_m << ",\n";
    ss << " \"module_type\": \"multinomial\",\n";
    ss << "\"observed_data_id\" : " << this->interface_observed_data_id_m
       << ",\n";
    ss << " \"input_type\" : \"" << this->input_type_m << "\",\n";
    ss << " \"density_component\": {\n";
    ss << "  \"lpdf_value\": " << sanitize_val(this->lpdf_value) << ",\n";
    ss << "  \"value\":[";
    if (this->lpdf_vec.size() == 0) {
      ss << "],\n";
    } else {
      for (size_t i = 0; i < this->lpdf_vec.size() - 1; i++) {
        ss << this->value_to_string(this->lpdf_vec[i]);
        ss << ", ";
      }
      ss << this->value_to_string(this->lpdf_vec[this->lpdf_vec.size() - 1]);

      ss << "],\n";
    }
    ss << "  \"expected_values\":[";
    if (this->expected_values.size() == 0) {
      ss << "],\n";
    } else {
      for (size_t i = 0; i < this->expected_values.size() - 1; i++) {
        ss << this->value_to_string(this->expected_values[i].final_value_m)
           << ", ";
      }
      ss << this->value_to_string(
          this->expected_values[this->expected_values.size() - 1]
              .final_value_m);

      ss << "],\n";
    }
    // no log_sd_values for multinomial
    ss << "  \"observed_values\":[";
    if (this->observed_values.size() == 0) {
      ss << "]\n";
    } else {
      for (size_t i = 0; i < this->observed_values.size() - 1; i++) {
        ss << this->observed_values[i].final_value_m << ", ";
      }
      ss << this->observed_values[this->observed_values.size() - 1]
                .final_value_m
         << "]\n";
    }
    ss << " }}\n";
    return ss.str();
  }

#ifdef TMB_MODEL

  template <typename Type>
  bool add_to_fims_tmb_internal() {
    std::shared_ptr<fims_info::Information<Type>> info =
        fims_info::Information<Type>::GetInstance();

    std::shared_ptr<fims_distributions::MultinomialLPMF<Type>> distribution =
        std::make_shared<fims_distributions::MultinomialLPMF<Type>>();

    distribution->id = this->id_m;
    distribution->observed_data_id_m = interface_observed_data_id_m;
    distribution->input_type = this->input_type_m;
    distribution->key.resize(this->key_m->size());
    for (size_t i = 0; i < this->key_m->size(); i++) {
      distribution->key[i] = this->key_m->at(i);
    }
    distribution->observed_values.resize(this->observed_values.size());
    for (size_t i = 0; i < this->observed_values.size(); i++) {
      distribution->observed_values[i] =
          this->observed_values[i].initial_value_m;
    }
    // set relative info
    distribution->expected_values.resize(this->expected_values.size());
    for (size_t i = 0; i < this->expected_values.size(); i++) {
      distribution->expected_values[i] =
          this->expected_values[i].initial_value_m;
    }
    this->check_offset("offset_expected", this->offset_expected);
    this->check_offset("offset_observed", this->offset_observed);
    distribution->offset_expected = this->offset_expected[0];
    distribution->offset_observed = this->offset_observed[0];

    info->density_components[distribution->id] = distribution;
    return true;
  }

  virtual bool add_to_fims_tmb() {
    this->add_to_fims_tmb_internal<TMB_FIMS_REAL_TYPE>();
    this->add_to_fims_tmb_internal<TMBAD_FIMS_TYPE>();

    return true;
  }

#endif
};

/**
 * @brief Rcpp interface for the Dirichlet-multinomial distribution.
 *
 * Use `methods::new(DDirichletMultinomDistribution)` in R to construct this
 * interface. The distribution models multivariate count data using expected
 * category probabilities and a positive linear overdispersion parameter.
 */
class DDirichletMultinomialDistributionsInterface
    : public DistributionsInterfaceBase {
 public:
  /**
   * @brief Observed data, which should be a vector of length K of integers.
   */
  VariableVector observed_values;
  /**
   * @brief The expected values, which should be a vector of length K where
   * each value specifies the probability of class k. Note that, unlike in R,
   * these probabilities must sum to 1.0.
   */
  VariableVector expected_values;
  /**
   * @brief The dimensions of the number of rows and columns of the
   * multivariate dataset.
   */
  RealVector dims;
  /**
   * @brief Linear overdispersion parameter. Must be greater than zero.
   */
  Variable theta;
  /**
   * @brief Vector that records the individual log probability function for each
   * observation.
   */
  RealVector lpdf_vec;

  /**
   * @brief User-supplied note associated with the distribution.
   */
  SharedString notes;

  /**
   * @brief The constructor.
   */
  DDirichletMultinomialDistributionsInterface() : DistributionsInterfaceBase() {
    DistributionsInterfaceBase::live_objects[this->id_m] =
        std::make_shared<DDirichletMultinomialDistributionsInterface>(*this);
    FIMSRcppInterfaceBase::fims_interface_objects.push_back(
        DistributionsInterfaceBase::live_objects[this->id_m]);
  }

  /**
   * @brief Construct a new DDirichletMultinomial Distributions Interface object
   *
   * @param other
   */
  DDirichletMultinomialDistributionsInterface(
      const DDirichletMultinomialDistributionsInterface &other)
      : DistributionsInterfaceBase(other),
        observed_values(other.observed_values),
        expected_values(other.expected_values),
        dims(other.dims),
        theta(other.theta),
        lpdf_vec(other.lpdf_vec),
        notes(other.notes) {}

  /**
   * @brief The destructor.
   */
  virtual ~DDirichletMultinomialDistributionsInterface() {}
  /**
   * @brief Gets the ID of the interface base object.
   * @return The ID.
   */
  virtual uint32_t get_id() { return this->id_m; }

  /**
   * @brief Set the unique ID for the observed data object.
   * @param observed_data_id Unique ID for the observed data object.
   */
  virtual bool set_observed_data(int observed_data_id) {
    this->interface_observed_data_id_m.set(observed_data_id);
    return true;
  }

  /**
   * @brief Sets pointers for data observations, random effects, or priors.
   *
   * @param input_type String that sets whether the distribution type is for
   * priors, random effects, or data.
   * @param ids Vector of unique ids for each linked parameter(s), derived
   * value(s), or observed data vector.
   */
  virtual bool set_distribution_links(std::string input_type,
                                      Rcpp::IntegerVector ids) {
    this->input_type_m.set(input_type);
    this->key_m->resize(ids.size());
    for (R_xlen_t i = 0; i < ids.size(); i++) {
      this->key_m->at(i) = ids[i];
    }
    return true;
  }

  /**
   * @brief Sets a user-supplied note for the distribution.
   * @param note Text to associate with the distribution.
   */
  void set_note(std::string note) { this->notes.set(note); }

  /**
   * @copydoc DnormDistributionsInterface::evaluate
   */
  virtual double evaluate() {
    fims_distributions::Dirichlet_multinomialLPMF<double> dirichlet_multinomial;
    // Declare TMBVector in this scope
    dirichlet_multinomial.observed_values.resize(this->observed_values.size());
    dirichlet_multinomial.expected_values.resize(this->expected_values.size());
    dirichlet_multinomial.theta = this->theta.initial_value_m;
    for (size_t i = 0; i < observed_values.size(); i++) {
      dirichlet_multinomial.observed_values[i] =
          this->observed_values[i].initial_value_m;
    }
    for (size_t i = 0; i < expected_values.size(); i++) {
      dirichlet_multinomial.expected_values[i] =
          this->expected_values[i].initial_value_m;
    }
    dirichlet_multinomial.dims.resize(2);
    dirichlet_multinomial.dims[0] = this->dims[0];
    dirichlet_multinomial.dims[1] = this->dims[1];
    return dirichlet_multinomial.evaluate();
  }

  /**
   * @copydoc DnormDistributionsInterface::finalize
   */
  void finalize() {
    if (this->finalized) {
      // log warning that finalize has been called more than once.
      FIMS_WARNING_LOG("DDirichletMultinomialDistributions  " +
                       fims::to_string(this->id_m) +
                       " has been finalized already.");
    }

    this->finalized = true;  // indicate this has been called already

    std::shared_ptr<fims_info::Information<double>> info =
        fims_info::Information<double>::GetInstance();

    fims_info::Information<double>::density_components_iterator it;

    // search for density component in Information
    it = info->density_components.find(this->id_m);
    // if not found, just return
    if (it == info->density_components.end()) {
      FIMS_WARNING_LOG("DDirichletMultinomialDistributions " +
                       fims::to_string(this->id_m) +
                       " not found in Information.");
      return;
    } else {
      std::shared_ptr<fims_distributions::Dirichlet_multinomialLPMF<double>>
          dirichlet_multinomial = std::dynamic_pointer_cast<
              fims_distributions::Dirichlet_multinomialLPMF<double>>(
              it->second);

      this->lpdf_value = dirichlet_multinomial->lpdf;

      size_t n_x = dirichlet_multinomial->lpdf_vec.size();
      this->lpdf_vec = Rcpp::NumericVector(n_x);
      if (this->expected_values.size() != n_x) {
        this->expected_values.resize(n_x);
      }
      if (this->observed_values.size() != n_x) {
        this->observed_values.resize(n_x);
      }
      for (size_t i = 0; i < this->lpdf_vec.size(); i++) {
        this->lpdf_vec[i] = dirichlet_multinomial->lpdf_vec[i];
        this->expected_values[i].final_value_m =
            dirichlet_multinomial->get_expected(i);
        if (dirichlet_multinomial->input_type != "data") {
          this->observed_values[i].final_value_m =
              dirichlet_multinomial->get_observed(i);
        }
      }
      if (dirichlet_multinomial->input_type == "data") {
        dims.resize(2);
        dims[0] = dirichlet_multinomial->dims[0];
        dims[1] = dirichlet_multinomial->dims[1];
        for (size_t i = 0; i < dims[0]; i++) {
          for (size_t j = 0; j < dims[1]; j++) {
            size_t idx = (i * dims[1]) + j;
            this->observed_values[idx].final_value_m =
                dirichlet_multinomial->get_observed(static_cast<size_t>(i),
                                                    static_cast<size_t>(j));
          }
        }
      }
    }
  }

  /**
   * @copydoc DnormDistributionsInterface::to_json
   */
  virtual std::string to_json() {
    std::stringstream ss;

    ss << "{\n";
    ss << " \"module_name\": \"density\",\n";
    ss << " \"module_id\": " << this->id_m << ",\n";
    ss << " \"module_type\": \"Dirichlet-multinomial\",\n";
    ss << "\"observed_data_id\" : " << this->interface_observed_data_id_m
       << ",\n";
    ss << " \"input_type\" : \"" << this->input_type_m << "\",\n";
    ss << " \"density_component\": {\n";
    ss << "  \"lpdf_value\": " << this->lpdf_value << ",\n";
    ss << "  \"value\":[";
    if (this->lpdf_vec.size() == 0) {
      ss << "],\n";
    } else {
      for (size_t i = 0; i < this->lpdf_vec.size() - 1; i++) {
        ss << this->value_to_string(this->lpdf_vec[i]);
        ss << ", ";
      }
      ss << this->value_to_string(this->lpdf_vec[this->lpdf_vec.size() - 1]);

      ss << "],\n";
    }
    ss << "  \"expected_values\":[";
    if (this->expected_values.size() == 0) {
      ss << "],\n";
    } else {
      for (size_t i = 0; i < this->expected_values.size() - 1; i++) {
        ss << this->value_to_string(this->expected_values[i].final_value_m)
           << ", ";
      }
      ss << this->value_to_string(
          this->expected_values[this->expected_values.size() - 1]
              .final_value_m);

      ss << "],\n";
    }
    // No log_sd values are used for the Dirichlet-multinomial distribution.
    ss << "  \"observed_values\":[";
    if (this->observed_values.size() == 0) {
      ss << "]\n";
    } else {
      for (size_t i = 0; i < this->observed_values.size() - 1; i++) {
        ss << this->observed_values[i].final_value_m << ", ";
      }
      ss << this->observed_values[this->observed_values.size() - 1]
                .final_value_m
         << "]\n";
    }
    ss << " }}\n";
    return ss.str();
  }

#ifdef TMB_MODEL

  template <typename Type>
  bool add_to_fims_tmb_internal() {
    FIMS_INFO_LOG("Adding Dirichlet-multinomial to FIMS.");
    std::shared_ptr<fims_info::Information<Type>> info =
        fims_info::Information<Type>::GetInstance();

    std::shared_ptr<fims_distributions::Dirichlet_multinomialLPMF<Type>>
        distribution = std::make_shared<
            fims_distributions::Dirichlet_multinomialLPMF<Type>>();

    distribution->id = this->id_m;
    distribution->theta = this->theta.initial_value_m;
    distribution->observed_data_id_m = interface_observed_data_id_m;
    distribution->input_type = this->input_type_m;
    distribution->key.resize(this->key_m->size());
    for (size_t i = 0; i < this->key_m->size(); i++) {
      distribution->key[i] = this->key_m->at(i);
    }
    distribution->observed_values.resize(this->observed_values.size());
    for (size_t i = 0; i < this->observed_values.size(); i++) {
      distribution->observed_values[i] =
          this->observed_values[i].initial_value_m;
    }
    // set relative info
    distribution->expected_values.resize(this->expected_values.size());
    for (size_t i = 0; i < this->expected_values.size(); i++) {
      distribution->expected_values[i] =
          this->expected_values[i].initial_value_m;
    }

    info->density_components[distribution->id] = distribution;
    FIMS_INFO_LOG("Done adding Dirichlet-multinomial to FIMS.");
    return true;
  }

  virtual bool add_to_fims_tmb() {
    this->add_to_fims_tmb_internal<TMB_FIMS_REAL_TYPE>();
    this->add_to_fims_tmb_internal<TMBAD_FIMS_TYPE>();

    return true;
  }

#endif
};

#endif
