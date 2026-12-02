
/**
 * @file density_components_base.hpp
 * @brief Declares the DensityComponentBase class, which is the base class for
 * all distribution functors.
 * @details This header defines two core templates used by concrete
 * distribution functors (e.g., NormalLPDF, LogNormalLPDF, MultinomialLPMF):
 * DistributionElementObject, which stores and resolves observed/expected
 * inputs, and DensityComponentBase, which adds shared bookkeeping for
 * log-likelihood contributions and simulation/reporting behavior.
 * @copyright This file is part of the NOAA, National Marine Fisheries Service
 * Fisheries Integrated Modeling System project. See LICENSE in the source
 * folder for reuse information.
 */
#ifndef DENSITY_COMPONENT_BASE_HPP
#define DENSITY_COMPONENT_BASE_HPP

#include "../../common/data_object.hpp"
#include "../../common/model_object.hpp"
#include "../../interface/interface.hpp"
#include "../../common/fims_vector.hpp"
#include "../../common/fims_math.hpp"

namespace fims_distributions {

/** @brief Base class for all module_name functors.
 *
 * @tparam Type The type of the module_name functor.
 *
 */
template <typename Type>
struct DensityComponentBase : public fims_model_object::FIMSObject<Type> {
  /**
   * @brief Classification of the input pathway for this distribution object.
   * Options used by accessor methods are, "prior", "random_effects", and
   *"data".
   */
  std::string input_type;

  /** @brief Observed data. */
  std::shared_ptr<fims_data_object::DataObject<Type>> data_observed_values;

  /** @brief Expected value vector for prior-based pathways. */
  fims::Vector<Type> expected_values;

  /** @brief Pointer to random effects vector. */
  fims::Vector<Type>* re = NULL;

  /** @brief Expected value vector for random-effects pathways. */
  fims::Vector<Type>* re_expected_values = NULL;

  /** @brief Expected value vector for data pathways. */
  fims::Vector<Type>* data_expected_values = NULL;

  /** @brief Vector of pointers where each entry points to a prior parameter. */
  std::vector<fims::Vector<Type>*> priors;

  /**
   * @brief Input value of distribution function for priors or random effects.
   */
  fims::Vector<Type> observed_values;

  /**
   * @brief The expected mean of the distribution; overrides expected values.
   */
  fims::Vector<Type> expected_mean;

  /**
   * @brief If "yes", `expected_mean` is used instead of `expected_values`. The
   * default is "no" leading to the use of `expected_values`.
   */
  std::string use_mean = std::string("no");

  // std::shared_ptr<DistributionElementObject<Type>> expected;
  // // Expected value of distribution function.

  /**
   * @brief Retrieve one observed value based on `input_type`.
   * @param i Index into the active observed source, e.g., vector or pointer.
   * @return Reference to the selected observed value.
   * @throws std::runtime_error If input_type is "prior" and priors is empty.
   */
  inline Type& get_observed(size_t i) {
    if (this->input_type == "data") {
      return data_observed_values->at(i);
    }
    if (this->input_type == "random_effects") {
      return (*re)[i];
    }
    if (this->input_type == "prior") {
      // Concatenate linked vectors in link order. Return a reference so
      // evaluation and prior simulation address exactly the same target.
      for (auto* prior : priors) {
        if (prior == nullptr || prior->size() == 0) {
          throw std::invalid_argument("Prior targets must be nonempty and linked.");
        }
        if (i < prior->size()) {
          return prior->at(i);
        }
        i -= prior->size();
      }
      throw std::out_of_range("Prior target index out of bounds.");
    }
    return observed_values[i];
  }

  /**
   * @brief Retrieve one observed matrix-like value based on `input_type`.
   * @param i Row index.
   * @param j Column index.
   * @return Reference to the selected observed value.
   */
  inline Type& get_observed(size_t i, size_t j) {
    if (this->input_type == "data") {
      return data_observed_values->at(i, j);
    }
    return observed_values[i * (j - 1) + j];
  }

  /**
   * @brief Retrieve one expected value based on `input_type` and `use_mean`.
   * @param i Index into the active expected source, e.g., vector or pointer.
   * @return Reference to the selected expected value.
   * @details If `use_mean == "yes"`, `expected_mean` overrides other expected
   * vectors and is accessed via scalar/vector semantics.
   */
  inline Type& get_expected(size_t i) {
    if (this->input_type == "data") {
      return (*data_expected_values)[i];
    } else if (this->input_type == "prior") {
      return this->use_mean == "yes"
                 ? this->expected_mean.at_time(i, this->get_n_x())
                 : this->expected_values.at_time(i, this->get_n_x());
    } else if (this->use_mean == "yes") {
      return this->expected_mean.get_force_scalar(i);
    } else if (this->input_type == "random_effects") {
      return (*re_expected_values)[i];
    } else {
      return this->expected_values.get_force_scalar(i);
    }
  }

  /**
   * @brief Get length of the active observed input vector.
   * @return Size of the observed input under the current `input_type`.
   */
  inline size_t get_n_x() {
    if (this->input_type == "data") {
      return this->data_observed_values->data.size();
    }
    if (this->input_type == "random_effects") {
      return (*re).size();
    }
    if (this->input_type == "prior") {
      size_t n = 0;
      for (auto* prior : priors) {
        if (prior == nullptr || prior->size() == 0) {
          throw std::invalid_argument("Prior targets must be nonempty and linked.");
        }
        n += prior->size();
      }
      if (n == 0) {
        throw std::invalid_argument("No prior targets defined.");
      }
      return n;
    }
    return observed_values.size();
  }

  /** @brief Validate independent prior hyperparameter dimensions. */
  void validate_prior(const fims::Vector<Type>& log_sd) {
    if (this->input_type == "prior") {
      size_t n = this->get_n_x();
      const auto& mean = this->use_mean == "yes" ? this->expected_mean
                                                : this->expected_values;
      mean.at_time(0, n);
      log_sd.at_time(0, n);
    }
  }

  /**
   * @brief Get length of the active expected input vector.
   * @return Size of the expected input under the current `input_type`.
   */
  inline size_t get_n_expected() {
    if (this->input_type == "data") {
      return (*data_expected_values).size();
    }
    if (this->input_type == "random_effects") {
      return (*re_expected_values).size();
    }
    if (this->input_type == "prior") {
      return this->expected_values.size();
    }
    return observed_values.size();
  }
  // id_g is the ID of the instance of the DensityComponentBase class.
  // this is like a memory tracker.
  // Assigning each one its own ID is a way to keep track of
  // all the instances of the DensityComponentBase class.
  /**
   * @brief Global unique identifier for distribution modules.
   */
  static uint32_t id_g;

  /**
   * @brief Total log probability density contribution of the distribution.
   *
   */
  Type lpdf;

  /**
   * @brief ID of observed data component.
   */
  int observed_data_id_m = -999;

  /**
   * @brief Vector storing observation-level log-likelihood contributions.
   */
  fims::Vector<Type> lpdf_vec;

  /**
   * @brief Boolean; if true, one-step-ahead (OSA) residuals are calculated.
   */
  bool osa_flag = false;

  /**
   * @brief Boolean; if true, data are simulated from the distribution.
   */
  bool simulate_flag = false;

  /**
   * @brief Unique ID for variable map that points to a fims::Vector.
   */
  std::vector<uint32_t> key;

#ifdef TMB_MODEL
  /**
   * @brief Pointer to the TMB objective function.
   */
  ::objective_function<Type>* of = nullptr;
#endif

  /**
   * @brief Constructor, which initializes default prior pointer state and ID.
   */
  DensityComponentBase() {
    // initialize the priors vector with a size of 1 and set the first element
    // to NULL
    this->priors.resize(1);
    this->priors[0] = NULL;
    this->id = DensityComponentBase::id_g++;
    this->register_self(this->id);
  }

  virtual ~DensityComponentBase() {}
  /**
   * @brief Evaluate the distribution-specific log-likelihood contribution.
   * @return Total log-likelihood contribution for the active inputs.
   */
  virtual const Type evaluate() = 0;
};

/** @brief Default id of the singleton distribution class
 */
template <typename Type>
uint32_t DensityComponentBase<Type>::id_g = 0;

}  // namespace fims_distributions

#endif /* DENSITY_COMPONENT_BASE_HPP */
